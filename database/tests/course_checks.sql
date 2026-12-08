\set ON_ERROR_STOP on
SET search_path = restaurant, public;
BEGIN;

-- Контроль целостности: нельзя бронировать стол больше его вместимости.
DO $$
DECLARE failed boolean := false;
BEGIN
  BEGIN
    INSERT INTO reservations(table_id,starts_at,ends_at,guest_count) VALUES (1,now()+interval '500 days',now()+interval '501 days',99);
  EXCEPTION WHEN OTHERS THEN failed := true;
  END;
  IF NOT failed THEN RAISE EXCEPTION 'capacity constraint was not enforced'; END IF;
END $$;

-- Контроль двойного бронирования: исключающее ограничение не допускает пересечение интервалов.
DO $$
DECLARE first_reservation bigint; failed boolean := false;
BEGIN
  INSERT INTO reservations(table_id,starts_at,ends_at,guest_count)
  VALUES (1,now()+interval '700 days',now()+interval '700 days 2 hours',1)
  RETURNING reservation_id INTO first_reservation;
  BEGIN
    INSERT INTO reservations(table_id,starts_at,ends_at,guest_count)
    VALUES (1,now()+interval '700 days 1 hour',now()+interval '700 days 3 hours',1);
  EXCEPTION WHEN exclusion_violation THEN failed := true;
  END;
  IF NOT failed THEN RAISE EXCEPTION 'overlapping reservation was accepted'; END IF;
END $$;

-- Контроль аналитики: materialized view содержит строки после seed.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM mv_daily_restaurant_metrics) THEN RAISE EXCEPTION 'metrics materialized view is empty'; END IF;
END $$;

-- Контроль транзакции: неверная сумма не добавляет платёж и не закрывает заказ.
DO $$
DECLARE v_order bigint; before_count bigint; after_count bigint;
BEGIN
  INSERT INTO orders(order_number,table_id,employee_id,status) VALUES ('TEST-ROLLBACK-'||nextval('order_number_seq'),1,1,'open') RETURNING order_id INTO v_order;
  PERFORM add_order_item(v_order,1,1);
  SELECT COUNT(*) INTO before_count FROM payments WHERE order_id=v_order;
  BEGIN PERFORM complete_order(v_order,1,'card'); EXCEPTION WHEN OTHERS THEN NULL; END;
  SELECT COUNT(*) INTO after_count FROM payments WHERE order_id=v_order;
  IF before_count<>after_count OR (SELECT status FROM orders WHERE order_id=v_order)<>'open' THEN RAISE EXCEPTION 'complete_order did not rollback'; END IF;
END $$;

ROLLBACK;
SELECT 'All course checks passed' AS result;
