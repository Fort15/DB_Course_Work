\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = pg_catalog;

DO $$
DECLARE
  table_key bigint;
  branch_key bigint;
  employee_key bigint;
  offer_key bigint;
  other_offer_key bigint;
  reservation_key bigint;
  order_key bigint;
  line_price numeric;
  start_time timestamptz := TIMESTAMPTZ '2100-01-01 12:00+00';
BEGIN
  SELECT table_id, restaurant_id INTO STRICT table_key, branch_key
  FROM restaurant.dining_tables ORDER BY table_id LIMIT 1;
  SELECT employee_id INTO STRICT employee_key FROM restaurant.employees
  WHERE restaurant_id = branch_key ORDER BY employee_id LIMIT 1;
  SELECT restaurant_menu_item_id, current_price INTO STRICT offer_key, line_price
  FROM restaurant.restaurant_menu_items WHERE restaurant_id = branch_key AND is_available
  ORDER BY restaurant_menu_item_id LIMIT 1;
  SELECT restaurant_menu_item_id INTO STRICT other_offer_key
  FROM restaurant.restaurant_menu_items WHERE restaurant_id <> branch_key AND is_available
  ORDER BY restaurant_menu_item_id LIMIT 1;

  SELECT reservation_id INTO STRICT reservation_key FROM restaurant.create_reservation(
    branch_key, NULL, start_time, start_time + interval '1 hour', 1, table_key);
  SELECT greatest(COALESCE(max(order_id), 0), reservation_key) + 1
  INTO order_key FROM restaurant.orders;
  INSERT INTO restaurant.orders(order_id, order_number, table_id, employee_id, reservation_id)
  OVERRIDING SYSTEM VALUE
  VALUES (order_key, 'TEST-DIMA-' || order_key, table_key, employee_key, reservation_key);

  BEGIN
    PERFORM restaurant.add_order_item(order_key, other_offer_key, 1);
    RAISE EXCEPTION 'expected cross-branch offer rejection';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> 'menu offer is unavailable for the order restaurant' THEN RAISE; END IF;
  END;

  IF restaurant.add_order_item(order_key, offer_key, 1) <> 1 THEN
    RAISE EXCEPTION 'expected first line number';
  END IF;
  PERFORM restaurant.complete_order(order_key, line_price, 'card');
  UPDATE restaurant.reservations SET status = 'completed' WHERE reservation_id = reservation_key;
  IF NOT EXISTS (
    SELECT 1 FROM restaurant.payments
    WHERE order_id = order_key AND status = 'successful' AND amount = line_price
  ) THEN RAISE EXCEPTION 'successful payment missing'; END IF;

  IF NOT EXISTS (
    SELECT 1 FROM restaurant.audit_log
    WHERE entity_name = 'orders' AND entity_id = order_key AND operation = 'INSERT'
      AND old_data IS NULL AND (new_data->>'reservation_id')::bigint = reservation_key
  ) OR NOT EXISTS (
    SELECT 1 FROM restaurant.audit_log
    WHERE entity_name = 'orders' AND entity_id = order_key AND operation = 'UPDATE'
      AND old_data->>'status' = 'open' AND new_data->>'status' = 'completed'
  ) THEN RAISE EXCEPTION 'order audit missing or has the wrong key'; END IF;

  IF NOT EXISTS (
    SELECT 1 FROM restaurant.audit_log
    WHERE entity_name = 'reservations' AND entity_id = reservation_key AND operation = 'INSERT'
      AND old_data IS NULL AND new_data->>'status' = 'confirmed'
  ) OR NOT EXISTS (
    SELECT 1 FROM restaurant.audit_log
    WHERE entity_name = 'reservations' AND entity_id = reservation_key AND operation = 'UPDATE'
      AND old_data->>'status' = 'confirmed' AND new_data->>'status' = 'completed'
  ) THEN RAISE EXCEPTION 'reservation audit missing'; END IF;

  DELETE FROM restaurant.payments WHERE order_id = order_key;
  DELETE FROM restaurant.orders WHERE order_id = order_key;
  DELETE FROM restaurant.reservations WHERE reservation_id = reservation_key;
  IF NOT EXISTS (
    SELECT 1 FROM restaurant.audit_log
    WHERE entity_name = 'orders' AND entity_id = order_key AND operation = 'DELETE'
      AND new_data IS NULL AND (old_data->>'reservation_id')::bigint = reservation_key
  ) OR NOT EXISTS (
    SELECT 1 FROM restaurant.audit_log
    WHERE entity_name = 'reservations' AND entity_id = reservation_key AND operation = 'DELETE'
      AND new_data IS NULL AND (old_data->>'reservation_id')::bigint = reservation_key
  ) THEN RAISE EXCEPTION 'delete audit missing or has the wrong key'; END IF;

  RAISE NOTICE 'Order % and reservation %: INSERT, UPDATE, DELETE audited; payment %',
    order_key, reservation_key, line_price;
END $$;

-- Материализованное представление обновляется после изменения данных.
REFRESH MATERIALIZED VIEW restaurant.mv_daily_restaurant_metrics;
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM restaurant.mv_daily_restaurant_metrics m
    FULL JOIN (
      SELECT closed_at::date AS metric_date, restaurant_id,
             count(*) AS completed_orders, sum(total) AS revenue
      FROM restaurant.vw_order_totals WHERE status = 'completed' GROUP BY 1, 2
    ) live USING (metric_date, restaurant_id)
    WHERE m.completed_orders IS DISTINCT FROM live.completed_orders
       OR m.revenue IS DISTINCT FROM live.revenue
  ) THEN RAISE EXCEPTION 'materialized totals differ from live totals'; END IF;
END $$;
ROLLBACK;
SELECT 'Dima checks passed' AS result;
