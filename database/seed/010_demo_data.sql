SET search_path = restaurant, public;

INSERT INTO restaurants (name, address, phone) VALUES
  ('Ресторан «Центральный»', 'Москва, Тверская улица, 10', '+74950000002'),
  ('Ресторан «Северный»', 'Москва, Ленинградский проспект, 25', '+74950000003');

INSERT INTO employees (restaurant_id, full_name, personnel_number)
SELECT r.restaurant_id, 'Сотрудник ' || gs, 'EMP-' || lpad(gs::text, 4, '0')
FROM generate_series(1, 18) gs
JOIN restaurants r ON r.restaurant_id = 1 + ((gs - 1) % 3);

INSERT INTO dining_tables (restaurant_id, table_number, seats)
SELECT r.restaurant_id, gs, 2 + (gs % 5)
FROM restaurants r CROSS JOIN generate_series(1, 20) gs;

INSERT INTO menu_categories(name) VALUES ('Закуски'),('Основные блюда'),('Десерты'),('Напитки');
INSERT INTO menu_items(category_id,name,description,current_price,is_available)
SELECT c.category_id, 'Блюдо ' || gs, 'Демонстрационное блюдо ' || gs, 180 + gs * 15, true
FROM generate_series(1, 40) gs JOIN menu_categories c ON c.category_id = 1 + ((gs - 1) % 4);
INSERT INTO restaurant_menu_items(restaurant_id,menu_item_id,current_price,is_available)
SELECT r.restaurant_id,m.menu_item_id,m.current_price + r.restaurant_id * 10,true FROM restaurants r CROSS JOIN menu_items m
ON CONFLICT (restaurant_id,menu_item_id) DO NOTHING;

INSERT INTO customers(full_name,phone)
SELECT 'Гость ' || gs, '+79' || lpad(gs::text, 9, '0') FROM generate_series(1, 1000) gs;

INSERT INTO orders(order_number,table_id,employee_id,customer_id,opened_at,closed_at,status)
SELECT 'SEED-' || gs, t.table_id, e.employee_id, c.customer_id,
       now() - (gs || ' hours')::interval, NULL, 'open'
FROM generate_series(1,1500) gs
JOIN dining_tables t ON t.restaurant_id = 1 + ((gs - 1) % 3) AND t.table_number = 1 + (gs % 20)
JOIN employees e ON e.restaurant_id=t.restaurant_id
 AND e.employee_id=(SELECT min(e2.employee_id) FROM employees e2 WHERE e2.restaurant_id=t.restaurant_id)
JOIN customers c ON c.customer_id = 1 + ((gs - 1) % 1000);

INSERT INTO order_items(order_id,line_number,menu_item_id,restaurant_menu_item_id,quantity,unit_price)
SELECT o.order_id, line_no, rmi.menu_item_id, rmi.restaurant_menu_item_id, 1 + (line_no % 3), rmi.current_price
FROM orders o
JOIN dining_tables t USING(table_id)
CROSS JOIN generate_series(1,3) line_no
JOIN restaurant_menu_items rmi ON rmi.restaurant_id=t.restaurant_id AND rmi.menu_item_id=1+((o.order_id + line_no) % 40);

INSERT INTO payments(order_id,amount,method,paid_at)
SELECT o.order_id,SUM(oi.quantity*oi.unit_price),CASE WHEN o.order_id%2=0 THEN 'card' ELSE 'cash' END,o.opened_at + interval '90 minutes'
FROM orders o JOIN order_items oi USING(order_id) WHERE o.order_number LIKE 'SEED-%' GROUP BY o.order_id,o.opened_at;

UPDATE orders
SET status = 'completed', closed_at = opened_at + interval '90 minutes'
WHERE order_number LIKE 'SEED-%';

INSERT INTO reservations(table_id,customer_id,starts_at,ends_at,guest_count,status)
SELECT t.table_id,c.customer_id,now() + (gs || ' days')::interval,now() + ((gs || ' days')::interval) + interval '2 hours',LEAST(t.seats, 2 + gs % 4),'confirmed'
FROM generate_series(1,120) gs
JOIN dining_tables t ON t.restaurant_id=1+((gs-1)%3) AND t.table_number=1+(gs%20)
JOIN customers c ON c.customer_id=1+((gs-1)%1000);

REFRESH MATERIALIZED VIEW mv_daily_restaurant_metrics;
ANALYZE;
