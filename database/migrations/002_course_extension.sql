BEGIN;
SET search_path = restaurant, public;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE restaurants (
    restaurant_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(120) NOT NULL UNIQUE CHECK (btrim(name) <> ''),
    address varchar(250) NOT NULL CHECK (btrim(address) <> ''),
    phone varchar(20) NOT NULL UNIQUE CHECK (phone ~ '^[+][0-9]{10,15}$'),
    is_active boolean NOT NULL DEFAULT true
);
ALTER TABLE employees ADD COLUMN restaurant_id bigint REFERENCES restaurants ON DELETE RESTRICT;
ALTER TABLE dining_tables ADD COLUMN restaurant_id bigint REFERENCES restaurants ON DELETE RESTRICT;
ALTER TABLE dining_tables ADD COLUMN is_active boolean NOT NULL DEFAULT true;
DO $$
DECLARE default_restaurant_id bigint;
BEGIN
  INSERT INTO restaurants (name, address, phone)
  VALUES ('Ресторан № 1', 'г. Москва, ул. Примерная, 1', '+74950000001')
  RETURNING restaurant_id INTO default_restaurant_id;
  UPDATE employees SET restaurant_id = default_restaurant_id;
  UPDATE dining_tables SET restaurant_id = default_restaurant_id;
END $$;
ALTER TABLE employees ALTER COLUMN restaurant_id SET NOT NULL;
ALTER TABLE dining_tables ALTER COLUMN restaurant_id SET NOT NULL;
ALTER TABLE dining_tables DROP CONSTRAINT dining_tables_table_number_key;
ALTER TABLE dining_tables ADD CONSTRAINT uq_dining_tables_restaurant_number UNIQUE (restaurant_id, table_number);

ALTER TABLE menu_items ADD COLUMN description text NOT NULL DEFAULT '';
CREATE TABLE restaurant_menu_items (
    restaurant_menu_item_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    restaurant_id bigint NOT NULL REFERENCES restaurants ON DELETE CASCADE,
    menu_item_id bigint NOT NULL REFERENCES menu_items ON DELETE RESTRICT,
    current_price numeric(10,2) NOT NULL CHECK (current_price > 0),
    is_available boolean NOT NULL DEFAULT true,
    UNIQUE (restaurant_id, menu_item_id)
);
INSERT INTO restaurant_menu_items (restaurant_id, menu_item_id, current_price, is_available)
SELECT r.restaurant_id, mi.menu_item_id, mi.current_price, mi.is_available
FROM restaurants r CROSS JOIN menu_items mi WHERE r.name = 'Ресторан № 1';

CREATE TABLE reservations (
    reservation_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_id bigint NOT NULL REFERENCES dining_tables ON DELETE RESTRICT,
    customer_id bigint REFERENCES customers ON DELETE SET NULL,
    starts_at timestamptz NOT NULL,
    ends_at timestamptz NOT NULL,
    guest_count smallint NOT NULL CHECK (guest_count > 0),
    status varchar(20) NOT NULL DEFAULT 'confirmed' CHECK (status IN ('pending','confirmed','completed','cancelled')),
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK (ends_at > starts_at),
    EXCLUDE USING gist (table_id WITH =, tstzrange(starts_at, ends_at, '[)') WITH &&)
      WHERE (status IN ('pending', 'confirmed'))
);

ALTER TABLE orders ADD COLUMN reservation_id bigint REFERENCES reservations ON DELETE SET NULL;
ALTER TABLE orders DROP CONSTRAINT orders_status_check;
UPDATE orders SET status = 'completed' WHERE status = 'closed';
ALTER TABLE orders ADD CONSTRAINT ck_orders_status CHECK (status IN ('open','paid','completed','cancelled'));
ALTER TABLE order_items ADD COLUMN restaurant_menu_item_id bigint REFERENCES restaurant_menu_items ON DELETE RESTRICT;
UPDATE order_items oi SET restaurant_menu_item_id = rmi.restaurant_menu_item_id
FROM restaurant_menu_items rmi WHERE rmi.restaurant_id = 1 AND rmi.menu_item_id = oi.menu_item_id;
ALTER TABLE order_items ALTER COLUMN restaurant_menu_item_id SET NOT NULL;

CREATE TABLE payments (
    payment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id bigint NOT NULL REFERENCES orders ON DELETE RESTRICT,
    amount numeric(10,2) NOT NULL CHECK (amount > 0),
    method varchar(20) NOT NULL CHECK (method IN ('cash','card','online')),
    paid_at timestamptz NOT NULL DEFAULT current_timestamp,
    status varchar(20) NOT NULL DEFAULT 'successful' CHECK (status IN ('successful','refunded','failed'))
);
CREATE TABLE audit_log (
    audit_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    entity_name text NOT NULL,
    entity_id bigint NOT NULL,
    operation text NOT NULL CHECK (operation IN ('INSERT','UPDATE','DELETE')),
    changed_at timestamptz NOT NULL DEFAULT current_timestamp,
    changed_by text NOT NULL DEFAULT current_user,
    old_data jsonb,
    new_data jsonb
);
CREATE SEQUENCE order_number_seq START 100000;

CREATE INDEX ix_orders_opened_at ON orders (opened_at);
CREATE INDEX ix_orders_table_opened_at ON orders (table_id, opened_at);
CREATE INDEX ix_reservations_starts_at ON reservations (starts_at);
CREATE INDEX ix_order_items_offer ON order_items (restaurant_menu_item_id);
CREATE INDEX ix_payments_paid_at ON payments (paid_at);

CREATE OR REPLACE FUNCTION enforce_reservation_capacity() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE table_seats smallint;
BEGIN
  SELECT seats INTO table_seats FROM dining_tables WHERE table_id = NEW.table_id;
  IF NEW.guest_count > table_seats THEN RAISE EXCEPTION 'guest count exceeds table capacity'; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_reservation_capacity BEFORE INSERT OR UPDATE OF table_id, guest_count ON reservations
FOR EACH ROW EXECUTE FUNCTION enforce_reservation_capacity();

CREATE OR REPLACE FUNCTION audit_change() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE record_id bigint;
BEGIN
  IF TG_OP = 'INSERT' THEN
    record_id := COALESCE((to_jsonb(NEW)->>'reservation_id')::bigint, (to_jsonb(NEW)->>'order_id')::bigint);
  ELSIF TG_OP = 'DELETE' THEN
    record_id := COALESCE((to_jsonb(OLD)->>'reservation_id')::bigint, (to_jsonb(OLD)->>'order_id')::bigint);
  ELSE
    record_id := COALESCE((to_jsonb(NEW)->>'reservation_id')::bigint, (to_jsonb(NEW)->>'order_id')::bigint);
  END IF;
  INSERT INTO restaurant.audit_log(entity_name, entity_id, operation, old_data, new_data)
  VALUES (TG_TABLE_NAME, record_id, TG_OP, CASE WHEN TG_OP = 'INSERT' THEN NULL ELSE to_jsonb(OLD) END,
          CASE WHEN TG_OP = 'DELETE' THEN NULL ELSE to_jsonb(NEW) END);
  RETURN COALESCE(NEW, OLD);
END $$;
CREATE TRIGGER trg_audit_reservations AFTER INSERT OR UPDATE OR DELETE ON reservations
FOR EACH ROW EXECUTE FUNCTION audit_change();
CREATE TRIGGER trg_audit_orders AFTER INSERT OR UPDATE OR DELETE ON orders
FOR EACH ROW EXECUTE FUNCTION audit_change();

CREATE OR REPLACE FUNCTION check_order_context() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM dining_tables t JOIN employees e ON e.employee_id = NEW.employee_id
    WHERE t.table_id = NEW.table_id AND t.restaurant_id = e.restaurant_id
  ) THEN RAISE EXCEPTION 'employee and table must belong to the same restaurant'; END IF;
  IF NEW.reservation_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM reservations r WHERE r.reservation_id = NEW.reservation_id AND r.table_id = NEW.table_id
  ) THEN RAISE EXCEPTION 'reservation must belong to the order table'; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_order_context BEFORE INSERT OR UPDATE OF table_id, employee_id, reservation_id ON orders
FOR EACH ROW EXECUTE FUNCTION check_order_context();

CREATE OR REPLACE FUNCTION check_order_item_restaurant() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM orders o JOIN dining_tables t ON t.table_id = o.table_id
    JOIN restaurant_menu_items rmi ON rmi.restaurant_menu_item_id = NEW.restaurant_menu_item_id
    WHERE o.order_id = NEW.order_id AND o.status = 'open' AND t.restaurant_id = rmi.restaurant_id
      AND rmi.menu_item_id = NEW.menu_item_id AND rmi.is_available
  ) THEN RAISE EXCEPTION 'menu offer is unavailable for the order restaurant'; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_order_item_restaurant BEFORE INSERT OR UPDATE ON order_items
FOR EACH ROW EXECUTE FUNCTION check_order_item_restaurant();

CREATE OR REPLACE FUNCTION check_payment_amount() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE order_total numeric; paid_total numeric;
BEGIN
  SELECT COALESCE(SUM(quantity * unit_price), 0) INTO order_total FROM order_items WHERE order_id = NEW.order_id;
  SELECT COALESCE(SUM(amount) FILTER (WHERE status = 'successful'), 0) INTO paid_total
    FROM payments WHERE order_id = NEW.order_id AND payment_id IS DISTINCT FROM NEW.payment_id;
  IF NEW.status = 'successful' AND paid_total + NEW.amount > order_total THEN
    RAISE EXCEPTION 'successful payments exceed order total';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_payment_amount BEFORE INSERT OR UPDATE OF order_id, amount, status ON payments
FOR EACH ROW EXECUTE FUNCTION check_payment_amount();

CREATE OR REPLACE FUNCTION create_reservation(p_restaurant_id bigint, p_customer_id bigint, p_starts_at timestamptz, p_ends_at timestamptz, p_guest_count integer, p_table_id bigint DEFAULT NULL)
RETURNS TABLE(reservation_id bigint, table_id bigint, status varchar) LANGUAGE plpgsql AS $$
DECLARE selected_table bigint;
BEGIN
  SELECT t.table_id INTO selected_table FROM dining_tables t
   WHERE t.restaurant_id = p_restaurant_id AND (p_table_id IS NULL OR t.table_id = p_table_id)
     AND t.seats >= p_guest_count AND t.is_active IS DISTINCT FROM false
     AND NOT EXISTS (SELECT 1 FROM reservations r WHERE r.table_id=t.table_id AND r.status IN ('pending','confirmed') AND tstzrange(r.starts_at,r.ends_at,'[)') && tstzrange(p_starts_at,p_ends_at,'[)'))
   ORDER BY t.seats, t.table_number LIMIT 1 FOR UPDATE;
  IF selected_table IS NULL THEN RAISE EXCEPTION 'no available table'; END IF;
  RETURN QUERY INSERT INTO reservations(table_id, customer_id, starts_at, ends_at, guest_count)
    VALUES (selected_table,p_customer_id,p_starts_at,p_ends_at,p_guest_count)
    RETURNING reservations.reservation_id,reservations.table_id,reservations.status;
END $$;

CREATE OR REPLACE FUNCTION add_order_item(p_order_id bigint, p_offer_id bigint, p_quantity integer)
RETURNS smallint LANGUAGE plpgsql AS $$
DECLARE next_line smallint;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM orders WHERE order_id=p_order_id AND status='open') THEN RAISE EXCEPTION 'order is not open'; END IF;
  SELECT COALESCE(MAX(line_number),0)+1 INTO next_line FROM order_items WHERE order_id=p_order_id;
  INSERT INTO order_items(order_id,line_number,menu_item_id,restaurant_menu_item_id,quantity,unit_price)
    SELECT p_order_id,next_line,rmi.menu_item_id,p_offer_id,p_quantity,rmi.current_price FROM restaurant_menu_items rmi WHERE rmi.restaurant_menu_item_id=p_offer_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'menu offer not found'; END IF;
  RETURN next_line;
END $$;

CREATE OR REPLACE FUNCTION complete_order(p_order_id bigint, p_amount numeric, p_method varchar)
RETURNS TABLE(order_id bigint, total numeric, status varchar) LANGUAGE plpgsql AS $$
DECLARE calculated_total numeric;
BEGIN
  PERFORM 1 FROM orders WHERE orders.order_id=p_order_id AND orders.status='open' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'order is not open'; END IF;
  SELECT COALESCE(SUM(quantity*unit_price),0) INTO calculated_total FROM order_items WHERE order_items.order_id=p_order_id;
  IF calculated_total = 0 OR p_amount <> calculated_total THEN RAISE EXCEPTION 'payment must equal order total'; END IF;
  INSERT INTO payments(order_id,amount,method) VALUES(p_order_id,p_amount,p_method);
  UPDATE orders SET status='completed', closed_at=current_timestamp WHERE orders.order_id=p_order_id;
  RETURN QUERY SELECT p_order_id, calculated_total, 'completed'::varchar;
END $$;

CREATE VIEW vw_order_totals AS
SELECT o.order_id,o.order_number,o.status,o.opened_at,o.closed_at,t.restaurant_id,COALESCE(SUM(oi.quantity*oi.unit_price),0)::numeric(12,2) AS total
FROM orders o JOIN dining_tables t USING(table_id) LEFT JOIN order_items oi USING(order_id)
GROUP BY o.order_id,t.restaurant_id;
CREATE VIEW vw_reservation_summary AS
SELECT r.*,t.restaurant_id,t.table_number,c.full_name AS customer_name FROM reservations r JOIN dining_tables t USING(table_id) LEFT JOIN customers c USING(customer_id);
CREATE MATERIALIZED VIEW mv_daily_restaurant_metrics AS
SELECT date_trunc('day',o.closed_at)::date AS metric_date,t.restaurant_id,COUNT(DISTINCT o.order_id) AS completed_orders,
       COALESCE(SUM(oi.quantity*oi.unit_price),0)::numeric(12,2) AS revenue
FROM orders o JOIN dining_tables t USING(table_id) LEFT JOIN order_items oi USING(order_id)
WHERE o.status='completed' GROUP BY 1,2;
CREATE UNIQUE INDEX uq_mv_daily_restaurant_metrics ON mv_daily_restaurant_metrics(metric_date,restaurant_id);
COMMIT;
