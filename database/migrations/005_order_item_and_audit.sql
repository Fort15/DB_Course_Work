BEGIN;
SET LOCAL search_path = restaurant, public;

-- Номенклатура определяется предложением филиала. Перед удалением
-- дублирующей колонки проверяем, что обе ссылки согласованы.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM order_items oi JOIN restaurant_menu_items rmi USING (restaurant_menu_item_id)
    WHERE oi.menu_item_id IS DISTINCT FROM rmi.menu_item_id
  ) THEN
    RAISE EXCEPTION 'order item and menu offer disagree';
  END IF;
END $$;
ALTER TABLE order_items DROP COLUMN menu_item_id;

CREATE OR REPLACE FUNCTION check_order_item_restaurant()
RETURNS trigger LANGUAGE plpgsql SET search_path = restaurant, pg_temp AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM orders o
    JOIN dining_tables t ON t.table_id = o.table_id
    JOIN restaurant_menu_items rmi ON rmi.restaurant_menu_item_id = NEW.restaurant_menu_item_id
    WHERE o.order_id = NEW.order_id AND o.status = 'open'
      AND t.restaurant_id = rmi.restaurant_id AND rmi.is_available
    FOR UPDATE OF o
  ) THEN
    RAISE EXCEPTION 'menu offer is unavailable for the order restaurant';
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION add_order_item(p_order_id bigint, p_offer_id bigint, p_quantity integer)
RETURNS smallint LANGUAGE plpgsql SET search_path = restaurant, pg_temp AS $$
DECLARE next_line smallint;
BEGIN
  PERFORM 1 FROM orders WHERE order_id = p_order_id AND status = 'open' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'order is not open'; END IF;
  SELECT COALESCE(MAX(line_number), 0) + 1 INTO next_line
  FROM order_items WHERE order_id = p_order_id;
  INSERT INTO order_items(order_id, line_number, restaurant_menu_item_id, quantity, unit_price)
  SELECT p_order_id, next_line, rmi.restaurant_menu_item_id, p_quantity, rmi.current_price
  FROM restaurant_menu_items rmi WHERE rmi.restaurant_menu_item_id = p_offer_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'menu offer not found'; END IF;
  RETURN next_line;
END $$;

CREATE OR REPLACE FUNCTION audit_change()
RETURNS trigger LANGUAGE plpgsql SET search_path = restaurant, pg_temp AS $$
DECLARE
  key_name text := TG_ARGV[0];
  before_row jsonb;
  after_row jsonb;
BEGIN
  IF TG_OP <> 'INSERT' THEN before_row := to_jsonb(OLD); END IF;
  IF TG_OP <> 'DELETE' THEN after_row := to_jsonb(NEW); END IF;
  INSERT INTO audit_log(entity_name, entity_id, operation, old_data, new_data)
  VALUES (TG_TABLE_NAME, (COALESCE(after_row, before_row)->>key_name)::bigint,
          TG_OP, before_row, after_row);
  RETURN NULL;  -- Результат AFTER-триггера не используется.
END $$;

CREATE OR REPLACE TRIGGER trg_audit_orders
AFTER INSERT OR UPDATE OR DELETE ON orders
FOR EACH ROW EXECUTE FUNCTION audit_change('order_id');
CREATE OR REPLACE TRIGGER trg_audit_reservations
AFTER INSERT OR UPDATE OR DELETE ON reservations
FOR EACH ROW EXECUTE FUNCTION audit_change('reservation_id');

-- В старых записях правильный номер заказа сохранился в снимке строки.
UPDATE audit_log
SET entity_id = (COALESCE(new_data, old_data)->>'order_id')::bigint
WHERE entity_name = 'orders'
  AND COALESCE(new_data, old_data)->>'order_id' IS NOT NULL
  AND entity_id IS DISTINCT FROM (COALESCE(new_data, old_data)->>'order_id')::bigint;

ALTER FUNCTION enforce_reservation_capacity() SET search_path = restaurant, pg_temp;
ALTER FUNCTION check_order_context() SET search_path = restaurant, pg_temp;
ALTER FUNCTION check_payment_amount() SET search_path = restaurant, pg_temp;
ALTER FUNCTION create_reservation(bigint, bigint, timestamptz, timestamptz, integer, bigint)
  SET search_path = restaurant, pg_temp;
ALTER FUNCTION complete_order(bigint, numeric, varchar) SET search_path = restaurant, pg_temp;
ALTER FUNCTION create_order_with_item(bigint, bigint, bigint, bigint, bigint, integer)
  SET search_path = restaurant, pg_temp;

COMMIT;
