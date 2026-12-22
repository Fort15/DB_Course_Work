BEGIN;
SET LOCAL search_path = restaurant, public;

-- 1. Отчёт продаж: выручка по месяцам, филиалам и категориям.
-- Берём три месяца до последней завершённой продажи включительно.
CREATE VIEW vw_monthly_categories AS
WITH period AS (
  SELECT date_trunc('month', COALESCE(MAX(closed_at), CURRENT_TIMESTAMP)) AS last_month
  FROM orders WHERE status = 'completed'
), months AS (
  SELECT month_start
  FROM period
  CROSS JOIN LATERAL generate_series(last_month - interval '2 months',
                                     last_month, interval '1 month') AS m(month_start)
), sales AS (
  SELECT date_trunc('month', o.closed_at) AS month_start, t.restaurant_id, mi.category_id,
         COUNT(DISTINCT o.order_id) AS checks, SUM(oi.quantity) AS portions,
         SUM(oi.quantity * oi.unit_price) AS revenue
  FROM orders o
  JOIN dining_tables t USING (table_id)
  JOIN order_items oi USING (order_id)
  JOIN restaurant_menu_items rmi USING (restaurant_menu_item_id)
  JOIN menu_items mi USING (menu_item_id)
  CROSS JOIN period
  WHERE o.status = 'completed'
    AND o.closed_at >= last_month - interval '2 months'
    AND o.closed_at < last_month + interval '1 month'
  GROUP BY 1, 2, 3
)
SELECT mo.month_start::date AS month, r.name AS restaurant, c.name AS category,
       COALESCE(s.checks, 0) AS checks, COALESCE(s.portions, 0) AS portions,
       COALESCE(s.revenue, 0) AS revenue
FROM months mo CROSS JOIN restaurants r CROSS JOIN menu_categories c
LEFT JOIN sales s USING (month_start, restaurant_id, category_id)
ORDER BY month, restaurant, category;

-- 2. Отчёт продаж: рейтинг блюд внутри каждого филиала.
CREATE VIEW vw_dish_ranking AS
WITH sales AS (
  SELECT t.restaurant_id, m.menu_item_id, m.name AS dish, SUM(oi.quantity) AS portions,
         SUM(oi.quantity * oi.unit_price) AS revenue
  FROM orders o JOIN dining_tables t USING (table_id)
  JOIN order_items oi USING (order_id)
  JOIN restaurant_menu_items rmi USING (restaurant_menu_item_id)
  JOIN menu_items m USING (menu_item_id)
  WHERE o.status = 'completed'
  GROUP BY t.restaurant_id, m.menu_item_id, m.name
), ranked AS (
  SELECT *, DENSE_RANK() OVER (PARTITION BY restaurant_id ORDER BY portions DESC) AS place
  FROM sales
)
SELECT r.name AS restaurant, ranked.menu_item_id, dish, portions, revenue, place
FROM ranked JOIN restaurants r USING (restaurant_id)
WHERE place <= 10
ORDER BY restaurant, place, ranked.menu_item_id;

-- 3. Официанты со средним чеком, включая не обслуживавших заказов: LEFT JOIN.
CREATE VIEW vw_employee_checks AS
WITH totals AS (
  SELECT order_id, employee_id, sum(quantity * unit_price) AS total
  FROM orders JOIN order_items USING (order_id)
  WHERE status = 'completed'
  GROUP BY order_id, employee_id
)
SELECT e.employee_id, e.full_name, count(t.order_id) AS orders_count,
       round(avg(t.total), 2) AS average_check
FROM employees e LEFT JOIN totals t USING (employee_id)
WHERE e.job_title = 'Официант'
GROUP BY e.employee_id, e.full_name;
COMMIT;
