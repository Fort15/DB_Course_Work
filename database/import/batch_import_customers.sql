-- Пакетная загрузка клиентов из CSV

\set ON_ERROR_STOP on

SET search_path = restaurant, public;

BEGIN;

-- 1. Временная таблица для исходных данных
CREATE TEMP TABLE customers_import_raw (
    row_no bigint GENERATED ALWAYS AS IDENTITY,
    full_name text,
    phone text
);

-- 2. Загружаем данные из CSV
\copy customers_import_raw (full_name, phone) FROM '/workspace/database/import/customers_batch.csv' WITH (FORMAT CSV, HEADER true, ENCODING 'UTF8')

-- 3. Проверяем загруженные данные
CREATE TEMP TABLE customers_import_check AS
WITH numbered_rows AS (
    SELECT
        row_no,
        full_name,
        phone,
        ROW_NUMBER() OVER (
            PARTITION BY phone
            ORDER BY row_no
        ) AS phone_number
    FROM customers_import_raw
)

SELECT
    row_no,
    full_name,
    phone,

    CASE
        WHEN full_name IS NULL OR btrim(full_name) = ''
            THEN 'Не указано имя'

        WHEN length(btrim(full_name)) > 120
            THEN 'Имя длиннее 120 символов'

        WHEN phone IS NULL OR btrim(phone) = ''
            THEN 'Не указан телефон'

        WHEN phone !~ '^[+][0-9]{10,15}$'
            THEN 'Неверный формат телефона'

        WHEN phone_number > 1
            THEN 'Дубликат телефона внутри файла'

        WHEN EXISTS (
            SELECT 1
            FROM customers c
            WHERE c.phone = numbered_rows.phone
        )
            THEN 'Телефон уже существует в БД'

        ELSE NULL
    END AS error_reason
FROM numbered_rows;

-- 4. Ошибочные строки
SELECT
    row_no,
    full_name,
    phone,
    error_reason
FROM customers_import_check
WHERE error_reason IS NOT NULL
ORDER BY row_no;

-- 5. Статистика проверки
SELECT
    COUNT(*) AS total_rows,
    COUNT(*) FILTER (
        WHERE error_reason IS NULL
    ) AS valid_rows,
    COUNT(*) FILTER (
        WHERE error_reason IS NOT NULL
    ) AS invalid_rows
FROM customers_import_check;

-- 6. Добавляем корректные записи в основную таблицу
INSERT INTO customers (full_name, phone)
SELECT
    btrim(full_name),
    btrim(phone)
FROM customers_import_check
WHERE error_reason IS NULL;

COMMIT;
