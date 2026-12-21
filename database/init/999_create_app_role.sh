#!/bin/sh
set -eu

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  --set=app_db_name="$POSTGRES_DB" --set=app_db_user="$APP_DB_USER" --set=app_db_password="$APP_DB_PASSWORD" <<'SQL'
CREATE ROLE :"app_db_user" LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT PASSWORD :'app_db_password';
GRANT CONNECT ON DATABASE :"app_db_name" TO :"app_db_user";
GRANT USAGE ON SCHEMA restaurant TO :"app_db_user";
SET search_path = restaurant, public;
GRANT SELECT ON restaurants, customers, dining_tables, employees, menu_categories, menu_items,
  restaurant_menu_items, reservations, orders, order_items, payments,
  vw_order_totals, vw_reservation_summary, mv_daily_restaurant_metrics TO :"app_db_user";
GRANT INSERT, UPDATE ON restaurants, dining_tables, restaurant_menu_items TO :"app_db_user";
GRANT INSERT, UPDATE, DELETE ON customers TO :"app_db_user";
GRANT INSERT ON orders, reservations, order_items, payments, audit_log TO :"app_db_user";
GRANT UPDATE (status) ON reservations TO :"app_db_user";
GRANT UPDATE (status, closed_at) ON orders TO :"app_db_user";
-- SELECT FOR UPDATE inside create_reservation and complete_order needs UPDATE rights.
GRANT USAGE ON SEQUENCE order_number_seq TO :"app_db_user";
REVOKE EXECUTE ON FUNCTION create_reservation(bigint, bigint, timestamptz, timestamptz, integer, bigint),
  add_order_item(bigint, bigint, integer), complete_order(bigint, numeric, varchar),
  create_order_with_item(bigint, bigint, bigint, bigint, bigint, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION create_reservation(bigint, bigint, timestamptz, timestamptz, integer, bigint),
  add_order_item(bigint, bigint, integer), complete_order(bigint, numeric, varchar),
  create_order_with_item(bigint, bigint, bigint, bigint, bigint, integer) TO :"app_db_user";
SQL
