SET search_path = restaurant, public;

-- 1. Выручка филиалов по месяцам: JOIN, GROUP BY.
SELECT r.name, date_trunc('month', o.closed_at)::date AS month, SUM(oi.quantity * oi.unit_price) AS revenue
FROM orders o JOIN dining_tables t USING(table_id) JOIN restaurants r USING(restaurant_id) JOIN order_items oi USING(order_id)
WHERE o.status='completed' GROUP BY r.name, 2 ORDER BY 2, 1;

-- 2. Топ блюд внутри каждого филиала: оконная функция RANK.
WITH sales AS (
 SELECT t.restaurant_id,m.name,SUM(oi.quantity) AS portions FROM orders o JOIN dining_tables t USING(table_id)
 JOIN order_items oi USING(order_id) JOIN menu_items m USING(menu_item_id) WHERE o.status='completed' GROUP BY 1,2
), ranked AS (SELECT *,RANK() OVER(PARTITION BY restaurant_id ORDER BY portions DESC) AS rank_in_restaurant FROM sales)
SELECT * FROM ranked WHERE rank_in_restaurant<=10 ORDER BY restaurant_id,rank_in_restaurant;

-- 3. Официанты со средним чеком, включая не обслуживавших заказов: LEFT JOIN.
WITH totals AS (SELECT order_id,employee_id,SUM(quantity*unit_price) total FROM orders JOIN order_items USING(order_id) WHERE status='completed' GROUP BY 1,2)
SELECT e.full_name,COUNT(t.order_id) orders_count,ROUND(AVG(t.total),2) average_check FROM employees e LEFT JOIN totals t USING(employee_id)
GROUP BY e.employee_id,e.full_name ORDER BY average_check DESC NULLS LAST;

-- 4. Клиенты без завершённых заказов: NOT EXISTS.
SELECT c.customer_id,c.full_name FROM customers c WHERE NOT EXISTS(SELECT 1 FROM orders o WHERE o.customer_id=c.customer_id AND o.status='completed');

-- 5. Конверсия бронирований по филиалам: многоэтапный CTE.
WITH reservation_orders AS (SELECT r.reservation_id,t.restaurant_id,EXISTS(SELECT 1 FROM orders o WHERE o.reservation_id=r.reservation_id) has_order FROM reservations r JOIN dining_tables t USING(table_id)),
 summary AS (SELECT restaurant_id,COUNT(*) reservations,COUNT(*) FILTER(WHERE has_order) converted FROM reservation_orders GROUP BY 1)
SELECT restaurant_id,reservations,converted,ROUND(100.0*converted/NULLIF(reservations,0),2) conversion_percent FROM summary;

-- 6. Динамика дневной выручки: LAG.
WITH daily AS (SELECT metric_date,restaurant_id,revenue,LAG(revenue) OVER(PARTITION BY restaurant_id ORDER BY metric_date) previous_revenue FROM mv_daily_restaurant_metrics)
SELECT *,revenue-previous_revenue AS delta FROM daily ORDER BY restaurant_id,metric_date;

-- 7. Активные и отменённые брони по столикам: HAVING.
SELECT t.restaurant_id,t.table_number,COUNT(*) reservations,COUNT(*) FILTER(WHERE r.status='cancelled') cancelled
FROM dining_tables t LEFT JOIN reservations r USING(table_id) GROUP BY t.restaurant_id,t.table_number HAVING COUNT(r.reservation_id)>0 ORDER BY reservations DESC;

-- 8. Повторные гости с датой предыдущего визита: ROW_NUMBER и LAG.
WITH visits AS (SELECT customer_id,closed_at,ROW_NUMBER() OVER(PARTITION BY customer_id ORDER BY closed_at) visit_number,LAG(closed_at) OVER(PARTITION BY customer_id ORDER BY closed_at) previous_visit FROM orders WHERE status='completed' AND customer_id IS NOT NULL)
SELECT c.full_name,v.* FROM visits v JOIN customers c USING(customer_id) WHERE visit_number>=2 ORDER BY c.full_name,v.closed_at;
