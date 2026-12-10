-- Генерация тестовых данных для проверки производительности.
-- Запускать после миграций и database/seed/010_demo_data.sql.
-- По умолчанию: 20 000 гостей + 20 000 заказов +
-- 60 000 позиций + 20 000 платежей = 120 000 записей.
-- Параметр можно изменить: psql -v p_order_count=20000 -f generate_performance_data.sql

\set ON_ERROR_STOP on
\if :{?p_order_count}
\else
\set p_order_count 20000
\endif

SET search_path = restaurant, public;
\timing on
BEGIN;

-- 1. Удаляем предыдущий PERF-набор.
DELETE FROM payments p
USING orders o
WHERE p.order_id = o.order_id AND o.order_number LIKE 'PERF-%';

DELETE FROM orders WHERE order_number LIKE 'PERF-%';

DELETE FROM audit_log
WHERE entity_name = 'orders'
  AND (old_data ->> 'order_number' LIKE 'PERF-%'
       OR new_data ->> 'order_number' LIKE 'PERF-%');

-- Удаляем старых нагрузочных гостей, если они больше не используются.
DELETE FROM customers c
WHERE c.full_name LIKE 'Нагрузочный гость %'
  AND (c.phone LIKE '+789%' OR c.phone LIKE '+7800%')
  AND NOT EXISTS (
      SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id
  );

-- 2. Создаём нагрузочных гостей.
INSERT INTO customers (full_name, phone)
SELECT
    'Нагрузочный гость ' || gs,
    '+78' || lpad((900000000 + gs)::text, 9, '0')
FROM generate_series(1, :p_order_count) AS s(gs)
ON CONFLICT (phone) DO NOTHING;

-- 3. Создаём заказы, используя существующие рестораны,
-- столики, официантов и нагрузочных гостей.
WITH restaurant_list AS (
    SELECT restaurant_id,
           ROW_NUMBER() OVER (ORDER BY restaurant_id) AS rn,
           COUNT(*) OVER () AS total
    FROM restaurants
    WHERE is_active = true
),
table_list AS (
    SELECT table_id, restaurant_id,
           ROW_NUMBER() OVER (PARTITION BY restaurant_id ORDER BY table_number) AS rn,
           COUNT(*) OVER (PARTITION BY restaurant_id) AS total
    FROM dining_tables
    WHERE is_active = true
),
waiter_list AS (
    SELECT employee_id, restaurant_id,
           ROW_NUMBER() OVER (PARTITION BY restaurant_id ORDER BY employee_id) AS rn,
           COUNT(*) OVER (PARTITION BY restaurant_id) AS total
    FROM employees
    WHERE job_title = 'Официант'
)
INSERT INTO orders (order_number, table_id, employee_id, customer_id, opened_at, status)
SELECT
    'PERF-' || g.n,
    t.table_id,
    w.employee_id,
    c.customer_id,
    now() - (g.n % 365) * interval '1 day' - interval '2 hours',
    'open'
FROM generate_series(1, :p_order_count) AS g(n)
JOIN restaurant_list r ON r.rn = 1 + ((g.n - 1) % r.total)
JOIN table_list t ON t.restaurant_id = r.restaurant_id
   AND t.rn = 1 + (((g.n - 1) / r.total) % t.total)
JOIN waiter_list w ON w.restaurant_id = r.restaurant_id
   AND w.rn = 1 + (((g.n - 1) / r.total) % w.total)
JOIN customers c ON c.phone = '+78' || lpad((900000000 + g.n)::text, 9, '0');

-- 4. Добавляем по три позиции в каждый нагрузочный заказ.
WITH available_offers AS (
    SELECT restaurant_id, menu_item_id, restaurant_menu_item_id, current_price,
           ROW_NUMBER() OVER (PARTITION BY restaurant_id ORDER BY menu_item_id) AS rn,
           COUNT(*) OVER (PARTITION BY restaurant_id) AS total
    FROM restaurant_menu_items
    WHERE is_available = true
),
performance_orders AS (
    SELECT o.order_id,
           substring(o.order_number FROM 6)::bigint AS order_no,
           t.restaurant_id
    FROM orders o
    JOIN dining_tables t USING (table_id)
    WHERE o.order_number LIKE 'PERF-%'
)
INSERT INTO order_items (
    order_id, line_number, menu_item_id, restaurant_menu_item_id, quantity, unit_price
)
SELECT
    o.order_id,
    s.line_no::smallint,
    m.menu_item_id,
    m.restaurant_menu_item_id,
    (1 + ((o.order_no + s.line_no) % 3))::smallint,
    m.current_price
FROM performance_orders o
CROSS JOIN generate_series(1, 3) AS s(line_no)
JOIN available_offers m ON m.restaurant_id = o.restaurant_id
   AND m.rn = 1 + ((o.order_no + s.line_no - 2) % m.total);

-- 5. Создаём по одному платежу на заказ.
INSERT INTO payments (order_id, amount, method, paid_at)
SELECT
    o.order_id,
    SUM(oi.quantity * oi.unit_price),
    'card',
    o.opened_at + interval '90 minutes'
FROM orders o
JOIN order_items oi USING (order_id)
WHERE o.order_number LIKE 'PERF-%'
GROUP BY o.order_id, o.opened_at;

-- Завершаем заказы после добавления позиций и оплаты.
UPDATE orders
SET status = 'completed',
    closed_at = opened_at + interval '90 minutes'
WHERE order_number LIKE 'PERF-%';

REFRESH MATERIALIZED VIEW mv_daily_restaurant_metrics;
ANALYZE customers;
ANALYZE orders;
ANALYZE order_items;
ANALYZE payments;

COMMIT;
