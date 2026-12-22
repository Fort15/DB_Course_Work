BEGIN;

SET search_path = restaurant, public;

CREATE INDEX IF NOT EXISTS ix_orders_employee_id ON orders(employee_id);
CREATE INDEX IF NOT EXISTS ix_orders_customer_opened_at ON orders(customer_id, opened_at DESC);

COMMIT;