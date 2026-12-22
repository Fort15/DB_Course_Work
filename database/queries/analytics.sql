SET search_path = restaurant, public;

-- 1. Отчёт: выручка по месяцам, филиалам и категориям.
SELECT * FROM vw_monthly_categories ORDER BY month, restaurant, category;

-- 2. Отчёт: рейтинг блюд внутри каждого филиала.
SELECT * FROM vw_dish_ranking ORDER BY restaurant, place, menu_item_id;

-- 3. Официанты со средним чеком, включая не обслуживавших заказов: LEFT JOIN.
SELECT * FROM vw_employee_checks ORDER BY average_check DESC NULLS LAST, employee_id;

-- 4. Клиенты без завершённых заказов.
SELECT c.customer_id, c.full_name
FROM customers c
WHERE NOT EXISTS (
  SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id AND o.status = 'completed'
)
ORDER BY c.customer_id;

-- 5. Доля завершённых визитов с заказом среди прошедших броней.
WITH visits AS (
  SELECT t.restaurant_id, EXISTS (
    SELECT 1 FROM orders o
    WHERE o.reservation_id = r.reservation_id AND o.status = 'completed'
  ) AS converted
  FROM reservations r JOIN dining_tables t USING (table_id)
  WHERE r.ends_at <= CURRENT_TIMESTAMP
), summary AS (
  SELECT restaurant_id, count(*) AS reservations,
         count(*) FILTER (WHERE converted) AS converted
  FROM visits GROUP BY restaurant_id
)
SELECT *, round(100.0 * converted / reservations, 2) AS conversion_percent
FROM summary ORDER BY restaurant_id;

-- 6. Изменение выручки к предыдущему дню с продажами.
WITH daily AS (
  SELECT metric_date, restaurant_id, revenue,
         lag(revenue) OVER (PARTITION BY restaurant_id ORDER BY metric_date) AS previous_revenue
  FROM mv_daily_restaurant_metrics
)
SELECT *, revenue - previous_revenue AS delta
FROM daily ORDER BY restaurant_id, metric_date;

-- 7. Столики с повторными отменами броней.
SELECT t.restaurant_id, t.table_number, count(*) AS reservations,
       count(*) FILTER (WHERE r.status = 'cancelled') AS cancelled
FROM dining_tables t JOIN reservations r USING (table_id)
GROUP BY t.restaurant_id, t.table_number
HAVING count(*) FILTER (WHERE r.status = 'cancelled') >= 2
ORDER BY cancelled DESC, t.restaurant_id, t.table_number;

-- 8. Повторные визиты и дата предыдущего заказа.
WITH visits AS (
  SELECT customer_id, order_id, closed_at, row_number() OVER w AS visit_number,
         lag(closed_at) OVER w AS previous_visit
  FROM orders
  WHERE status = 'completed' AND customer_id IS NOT NULL AND closed_at IS NOT NULL
  WINDOW w AS (PARTITION BY customer_id ORDER BY closed_at, order_id)
)
SELECT c.full_name, v.*
FROM visits v JOIN customers c USING (customer_id)
WHERE visit_number >= 2 ORDER BY v.customer_id, v.visit_number;
