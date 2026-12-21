\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = restaurant, public;

DO $$
DECLARE
  branch bigint;
  desk bigint;
  waiter bigint;
  first_offer bigint;
  second_offer bigint;
  test_order bigint;
  category_name text;
  report_month date;
BEGIN
  INSERT INTO restaurants(name, address, phone)
  VALUES ('Тест отчётов', 'Тестовая, 1', '+70000000000001') RETURNING restaurant_id INTO branch;
  INSERT INTO dining_tables(restaurant_id, table_number, seats)
  VALUES (branch, 1, 4) RETURNING table_id INTO desk;
  INSERT INTO employees(restaurant_id, full_name, personnel_number, job_title)
  VALUES (branch, 'Тестовый официант', 'REPORT-TEST', 'Официант') RETURNING employee_id INTO waiter;

  SELECT c.name INTO STRICT category_name
  FROM menu_categories c JOIN menu_items m USING (category_id)
  GROUP BY c.category_id HAVING count(*) >= 2 ORDER BY c.category_id LIMIT 1;

  INSERT INTO restaurant_menu_items(restaurant_id, menu_item_id, current_price)
  SELECT branch, m.menu_item_id, 100 * row_number() OVER (ORDER BY m.menu_item_id)
  FROM menu_items m JOIN menu_categories c USING (category_id)
  WHERE c.name = category_name ORDER BY m.menu_item_id LIMIT 2;
  SELECT restaurant_menu_item_id INTO STRICT first_offer FROM restaurant_menu_items
  WHERE restaurant_id = branch AND current_price = 100;
  SELECT restaurant_menu_item_id INTO STRICT second_offer FROM restaurant_menu_items
  WHERE restaurant_id = branch AND current_price = 200;

  SELECT created_order_id INTO test_order FROM create_order_with_item(desk, waiter, NULL, NULL, first_offer, 2);
  PERFORM add_order_item(test_order, second_offer, 1);
  PERFORM complete_order(test_order, 400, 'card');
  SELECT created_order_id INTO test_order FROM create_order_with_item(desk, waiter, NULL, NULL, first_offer, 1);
  PERFORM complete_order(test_order, 100, 'cash');
  PERFORM create_order_with_item(desk, waiter, NULL, NULL, second_offer, 10);
  UPDATE restaurant_menu_items SET current_price = 900 WHERE restaurant_id = branch;
  report_month := date_trunc('month', CURRENT_TIMESTAMP)::date;

  IF NOT EXISTS (SELECT FROM vw_monthly_categories WHERE restaurant = 'Тест отчётов'
      AND month = report_month AND category = category_name
      AND checks = 2 AND portions = 4 AND revenue = 500)
     OR NOT EXISTS (SELECT FROM vw_monthly_categories WHERE restaurant = 'Тест отчётов'
      AND month = report_month AND category <> category_name AND checks = 0 AND revenue = 0)
  THEN RAISE EXCEPTION 'monthly sales mismatch'; END IF;

  IF (SELECT count(*) FROM vw_dish_ranking WHERE restaurant = 'Тест отчётов'
      AND ((place = 1 AND portions = 3 AND revenue = 300)
        OR (place = 2 AND portions = 1 AND revenue = 200))) <> 2
  THEN RAISE EXCEPTION 'ranking mismatch'; END IF;

  IF NOT EXISTS (SELECT FROM vw_employee_checks WHERE employee_id = waiter
      AND orders_count = 2 AND average_check = 250)
  THEN RAISE EXCEPTION 'average check mismatch'; END IF;
END $$;

SELECT * FROM vw_monthly_categories WHERE restaurant = 'Тест отчётов' AND checks > 0;
SELECT * FROM vw_dish_ranking WHERE restaurant = 'Тест отчётов' ORDER BY place;
SELECT * FROM vw_employee_checks WHERE full_name = 'Тестовый официант';
ROLLBACK;
