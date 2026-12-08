-- Терминал 1. После INSERT соединение удерживает блокировку столика десять секунд.
SET search_path = restaurant, public;
BEGIN;
SELECT * FROM create_reservation(1, NULL, TIMESTAMPTZ '2031-06-01 19:00:00+03',
                                  TIMESTAMPTZ '2031-06-01 21:00:00+03', 2, 1);
SELECT pg_sleep(10);
COMMIT;
