-- Терминал 2. Запустить, пока первый терминал находится внутри pg_sleep().
-- Вторая операция ожидает блокировку и затем завершается ошибкой конфликта:
-- «no available table» или нарушением исключающего ограничения.
SET search_path = restaurant, public;
SELECT * FROM create_reservation(1, NULL, TIMESTAMPTZ '2031-06-01 19:00:00+03',
                                  TIMESTAMPTZ '2031-06-01 21:00:00+03', 2, 1);
