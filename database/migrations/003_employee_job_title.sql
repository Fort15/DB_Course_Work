BEGIN;

SET search_path = restaurant, public;

ALTER TABLE employees
ADD COLUMN job_title varchar(50);

UPDATE employees
SET job_title = 'Официант'
WHERE job_title IS NULL;

ALTER TABLE employees
ALTER COLUMN job_title SET NOT NULL;

ALTER TABLE employees
ADD CONSTRAINT ck_employees_job_title
CHECK (
    job_title IN (
        'Управляющий',
        'Администратор',
        'Шеф-повар',
        'Повар',
        'Официант'
    )
);

COMMIT;