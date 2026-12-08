BEGIN;
CREATE SCHEMA restaurant;
SET search_path = restaurant, public;

CREATE TABLE customers (
    customer_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name varchar(120) NOT NULL CHECK (btrim(full_name) <> ''),
    phone varchar(20) NOT NULL UNIQUE CHECK (phone ~ '^[+][0-9]{10,15}$')
);
CREATE TABLE employees (
    employee_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name varchar(120) NOT NULL CHECK (btrim(full_name) <> ''),
    personnel_number varchar(20) NOT NULL UNIQUE CHECK (btrim(personnel_number) <> '')
);
CREATE TABLE dining_tables (
    table_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_number smallint NOT NULL UNIQUE CHECK (table_number > 0),
    seats smallint NOT NULL CHECK (seats BETWEEN 1 AND 20)
);
CREATE TABLE menu_categories (
    category_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name varchar(80) NOT NULL UNIQUE CHECK (btrim(name) <> '')
);
CREATE TABLE menu_items (
    menu_item_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_id bigint NOT NULL REFERENCES menu_categories ON DELETE RESTRICT,
    name varchar(120) NOT NULL CHECK (btrim(name) <> ''),
    current_price numeric(10,2) NOT NULL CHECK (current_price > 0),
    is_available boolean NOT NULL DEFAULT true,
    UNIQUE (category_id, name)
);
CREATE TABLE orders (
    order_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_number varchar(30) NOT NULL UNIQUE,
    table_id bigint NOT NULL REFERENCES dining_tables ON DELETE RESTRICT,
    employee_id bigint NOT NULL REFERENCES employees ON DELETE RESTRICT,
    customer_id bigint REFERENCES customers ON DELETE SET NULL,
    opened_at timestamptz NOT NULL DEFAULT current_timestamp,
    closed_at timestamptz,
    status varchar(20) NOT NULL DEFAULT 'open' CHECK (status IN ('open','closed','cancelled'))
);
CREATE TABLE order_items (
    order_id bigint NOT NULL REFERENCES orders ON DELETE CASCADE,
    line_number smallint NOT NULL CHECK (line_number > 0),
    menu_item_id bigint NOT NULL REFERENCES menu_items ON DELETE RESTRICT,
    quantity smallint NOT NULL CHECK (quantity BETWEEN 1 AND 100),
    unit_price numeric(10,2) NOT NULL CHECK (unit_price > 0),
    PRIMARY KEY (order_id, line_number)
);
COMMIT;
