BEGIN;

SET search_path = restaurant, public;

-- Удаляем исследуемые индексы
DROP INDEX IF EXISTS ix_orders_employee_id;
DROP INDEX IF EXISTS ix_orders_customer_opened_at;
DROP INDEX IF EXISTS ix_orders_table_opened_at;

-- Запрос 1. Заказы сотрудника
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM orders
WHERE employee_id = 10;

-- Запрос 2. История заказов клиента
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM orders
WHERE customer_id = 1
ORDER BY opened_at DESC;

-- Запрос 3. Последние заказы столика
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM orders
WHERE table_id = 1
ORDER BY opened_at DESC
LIMIT 20;

-- Создаём индексы
CREATE INDEX ix_orders_employee_id
ON orders(employee_id);

CREATE INDEX ix_orders_customer_opened_at
ON orders(customer_id, opened_at DESC);

CREATE INDEX ix_orders_table_opened_at
ON orders(table_id, opened_at);

-- Повторяем запросы после оптимизации

EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM orders
WHERE employee_id = 10;

EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM orders
WHERE customer_id = 1
ORDER BY opened_at DESC;

EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM orders
WHERE table_id = 1
ORDER BY opened_at DESC
LIMIT 20;

ROLLBACK;