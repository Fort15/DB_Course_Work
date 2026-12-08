-- Запускать ТОЛЬКО после demo-data. Параметр p_order_count меняет объём нагрузки.
-- Пример: psql -v p_order_count=120000 -f generate_performance_data.sql
\if :{?p_order_count}
\else
\set p_order_count 120000
\endif
SET search_path = restaurant, public;
SELECT setseed(0.42);

INSERT INTO customers(full_name,phone)
SELECT 'Нагрузочный гость ' || gs, '+78' || lpad(gs::text, 9, '0')
FROM generate_series(100000,129999) gs ON CONFLICT (phone) DO NOTHING;

INSERT INTO orders(order_number,table_id,employee_id,customer_id,opened_at,closed_at,status)
SELECT 'PERF-' || gs,t.table_id,e.employee_id,c.customer_id,
       now() - ((gs % 730) || ' days')::interval,NULL,'open'
FROM generate_series(1,:p_order_count) gs
JOIN dining_tables t ON t.restaurant_id=1+((gs-1)%3) AND t.table_number=1+(gs%20)
JOIN employees e ON e.restaurant_id=t.restaurant_id AND e.employee_id=(SELECT min(e2.employee_id) FROM employees e2 WHERE e2.restaurant_id=t.restaurant_id)
JOIN customers c ON c.phone='+78' || lpad((100000+(gs%30000))::text,9,'0');

INSERT INTO order_items(order_id,line_number,menu_item_id,restaurant_menu_item_id,quantity,unit_price)
SELECT o.order_id,ln,rmi.menu_item_id,rmi.restaurant_menu_item_id,1+(ln%3),rmi.current_price
FROM orders o JOIN dining_tables t USING(table_id) CROSS JOIN generate_series(1,3) ln
JOIN restaurant_menu_items rmi ON rmi.restaurant_id=t.restaurant_id AND rmi.menu_item_id=1+((o.order_id+ln)%40)
WHERE o.order_number LIKE 'PERF-%';

INSERT INTO payments(order_id,amount,method,paid_at)
SELECT o.order_id,SUM(oi.quantity*oi.unit_price),'card',o.opened_at + interval '90 minutes'
FROM orders o JOIN order_items oi USING(order_id) WHERE o.order_number LIKE 'PERF-%'
GROUP BY o.order_id,o.opened_at;
UPDATE orders SET status='completed',closed_at=opened_at + interval '90 minutes' WHERE order_number LIKE 'PERF-%';
ANALYZE;
REFRESH MATERIALIZED VIEW mv_daily_restaurant_metrics;
