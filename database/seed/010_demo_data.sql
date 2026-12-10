SET search_path = restaurant, public;

-- Филиалы
INSERT INTO restaurants (name, address, phone) VALUES
  ('Ресторан «Центральный»', 'Москва, Тверская улица, 10', '+74950000002'),
  ('Ресторан «Северный»', 'Москва, Ленинградский проспект, 25', '+74950000003'),
  ('Ресторан «Петербургский»', 'Санкт-Петербург, Невский проспект, 45', '+78120000004'),
  ('Ресторан «Казанский»', 'Казань, улица Баумана, 15', '+78430000005');


-- Работники
WITH staff(restaurant_name, full_name, personnel_number, job_title) AS (
    VALUES
        ('Ресторан № 1', 'Иван Петров', 'EMP-0001', 'Управляющий'),
        ('Ресторан № 1', 'Анна Смирнова', 'EMP-0002', 'Администратор'),
        ('Ресторан № 1', 'Алексей Волков', 'EMP-0003', 'Шеф-повар'),
        ('Ресторан № 1', 'Мария Иванова', 'EMP-0004', 'Повар'),
        ('Ресторан № 1', 'Дмитрий Соколов', 'EMP-0005', 'Повар'),
        ('Ресторан № 1', 'Екатерина Морозова', 'EMP-0006', 'Официант'),
        ('Ресторан № 1', 'Сергей Новиков', 'EMP-0007', 'Официант'),
        ('Ресторан № 1', 'Ольга Павлова', 'EMP-0008', 'Официант'),
        ('Ресторан № 1', 'Артём Кузнецов', 'EMP-0009', 'Официант'),
        ('Ресторан № 1', 'Наталья Фёдорова', 'EMP-0010', 'Официант'),

        ('Ресторан «Центральный»', 'Максим Орлов', 'EMP-0011', 'Управляющий'),
        ('Ресторан «Центральный»', 'Елена Попова', 'EMP-0012', 'Администратор'),
        ('Ресторан «Центральный»', 'Роман Егоров', 'EMP-0013', 'Шеф-повар'),
        ('Ресторан «Центральный»', 'Дарья Белова', 'EMP-0014', 'Повар'),
        ('Ресторан «Центральный»', 'Никита Васильев', 'EMP-0015', 'Повар'),
        ('Ресторан «Центральный»', 'Ирина Зайцева', 'EMP-0016', 'Официант'),
        ('Ресторан «Центральный»', 'Павел Михайлов', 'EMP-0017', 'Официант'),
        ('Ресторан «Центральный»', 'Софья Григорьева', 'EMP-0018', 'Официант'),
        ('Ресторан «Центральный»', 'Кирилл Андреев', 'EMP-0019', 'Официант'),
        ('Ресторан «Центральный»', 'Виктория Тарасова', 'EMP-0020', 'Официант'),

        ('Ресторан «Северный»', 'Андрей Лебедев', 'EMP-0021', 'Управляющий'),
        ('Ресторан «Северный»', 'Юлия Семёнова', 'EMP-0022', 'Администратор'),
        ('Ресторан «Северный»', 'Михаил Козлов', 'EMP-0023', 'Шеф-повар'),
        ('Ресторан «Северный»', 'Алина Новикова', 'EMP-0024', 'Повар'),
        ('Ресторан «Северный»', 'Тимур Захаров', 'EMP-0025', 'Повар'),
        ('Ресторан «Северный»', 'Полина Волкова', 'EMP-0026', 'Официант'),
        ('Ресторан «Северный»', 'Глеб Соловьёв', 'EMP-0027', 'Официант'),
        ('Ресторан «Северный»', 'Валерия Николаева', 'EMP-0028', 'Официант'),
        ('Ресторан «Северный»', 'Денис Макаров', 'EMP-0029', 'Официант'),
        ('Ресторан «Северный»', 'Ксения Орлова', 'EMP-0030', 'Официант'),

        ('Ресторан «Петербургский»', 'Станислав Беляев', 'EMP-0031', 'Управляющий'),
        ('Ресторан «Петербургский»', 'Елизавета Комарова', 'EMP-0032', 'Администратор'),
        ('Ресторан «Петербургский»', 'Владимир Громов', 'EMP-0033', 'Шеф-повар'),
        ('Ресторан «Петербургский»', 'Арина Киселёва', 'EMP-0034', 'Повар'),
        ('Ресторан «Петербургский»', 'Олег Виноградов', 'EMP-0035', 'Повар'),
        ('Ресторан «Петербургский»', 'Татьяна Соколова', 'EMP-0036', 'Официант'),
        ('Ресторан «Петербургский»', 'Матвей Жуков', 'EMP-0037', 'Официант'),
        ('Ресторан «Петербургский»', 'Анастасия Фролова', 'EMP-0038', 'Официант'),
        ('Ресторан «Петербургский»', 'Илья Миронов', 'EMP-0039', 'Официант'),
        ('Ресторан «Петербургский»', 'Вероника Павлова', 'EMP-0040', 'Официант'),

        ('Ресторан «Казанский»', 'Руслан Ахметов', 'EMP-0041', 'Управляющий'),
        ('Ресторан «Казанский»', 'Лилия Галеева', 'EMP-0042', 'Администратор'),
        ('Ресторан «Казанский»', 'Айдар Сафин', 'EMP-0043', 'Шеф-повар'),
        ('Ресторан «Казанский»', 'Эмиль Хабибуллин', 'EMP-0044', 'Повар'),
        ('Ресторан «Казанский»', 'Зарина Якупова', 'EMP-0045', 'Повар'),
        ('Ресторан «Казанский»', 'Булат Нуриев', 'EMP-0046', 'Официант'),
        ('Ресторан «Казанский»', 'Динара Шакирова', 'EMP-0047', 'Официант'),
        ('Ресторан «Казанский»', 'Ринат Хасанов', 'EMP-0048', 'Официант'),
        ('Ресторан «Казанский»', 'Алия Каримова', 'EMP-0049', 'Официант'),
        ('Ресторан «Казанский»', 'Марат Валеев', 'EMP-0050', 'Официант')
)
INSERT INTO employees (
    restaurant_id,
    full_name,
    personnel_number,
    job_title
)
SELECT
    r.restaurant_id,
    s.full_name,
    s.personnel_number,
    s.job_title
FROM staff s
JOIN restaurants r ON r.name = s.restaurant_name;


-- Столики
INSERT INTO dining_tables (
    restaurant_id,
    table_number,
    seats
)
SELECT
    r.restaurant_id,
    s.table_number,
    CASE
        WHEN s.table_number <= 6 THEN 2
        WHEN s.table_number <= 15 THEN 4
        WHEN s.table_number <= 18 THEN 6
        ELSE 8
    END
FROM restaurants r
CROSS JOIN generate_series(1, 20) AS s(table_number);


-- Категории блюд
INSERT INTO menu_categories(name) VALUES ('Закуски'),('Основные блюда'),('Десерты'),('Напитки');
WITH dishes(category_name, name, description, price) AS (
    VALUES
        ('Закуски', 'Брускетта с томатами', 'Поджаренный хлеб с томатами и базиликом', 390),
        ('Закуски', 'Брускетта с лососем', 'Брускетта со слабосоленым лососем и сливочным сыром', 590),
        ('Закуски', 'Салат Цезарь с курицей', 'Салат с курицей, листьями салата, сухариками и соусом Цезарь', 620),
        ('Закуски', 'Салат с креветками', 'Салат с тигровыми креветками и овощами', 750),
        ('Закуски', 'Тартар из говядины', 'Тартар из говяжьей вырезки с соусом и специями', 890),
        ('Закуски', 'Сырная тарелка', 'Ассорти европейских сыров с медом и орехами', 790),
        ('Закуски', 'Креветки в чесночном соусе', 'Обжаренные креветки с чесноком и зеленью', 850),
        ('Закуски', 'Жюльен с грибами', 'Запеченные грибы со сливочным соусом и сыром', 490),
        ('Закуски', 'Салат Капрезе', 'Томаты, моцарелла и свежий базилик', 550),
        ('Закуски', 'Овощная нарезка', 'Ассорти свежих сезонных овощей', 390),

        ('Основные блюда', 'Стейк Рибай', 'Мраморная говядина с гарниром', 1490),
        ('Основные блюда', 'Филе миньон', 'Стейк из говяжьей вырезки', 1690),
        ('Основные блюда', 'Лосось на гриле', 'Филе лосося с овощами', 1190),
        ('Основные блюда', 'Паста Карбонара', 'Паста с беконом, сыром и сливочным соусом', 690),
        ('Основные блюда', 'Паста с морепродуктами', 'Паста с креветками и мидиями', 890),
        ('Основные блюда', 'Куриное филе с овощами', 'Куриное филе с запеченными овощами', 720),
        ('Основные блюда', 'Фирменный бургер', 'Говяжья котлета, сыр, овощи и фирменный соус', 790),
        ('Основные блюда', 'Том-ям с креветками', 'Тайский суп с креветками и кокосовым молоком', 850),
        ('Основные блюда', 'Ризотто с грибами', 'Рис арборио с грибами и пармезаном', 690),
        ('Основные блюда', 'Домашние пельмени', 'Пельмени с мясной начинкой и сметаной', 590),

        ('Десерты', 'Тирамису', 'Классический итальянский десерт с маскарпоне', 450),
        ('Десерты', 'Чизкейк Нью-Йорк', 'Классический сливочный чизкейк', 420),
        ('Десерты', 'Шоколадный фондан', 'Шоколадный десерт с жидкой начинкой', 490),
        ('Десерты', 'Панна-котта', 'Сливочный десерт с ягодным соусом', 390),
        ('Десерты', 'Медовик', 'Медовый торт со сметанным кремом', 390),
        ('Десерты', 'Наполеон', 'Слоеный торт с заварным кремом', 420),
        ('Десерты', 'Мороженое ассорти', 'Три шарика мороженого на выбор', 350),
        ('Десерты', 'Яблочный штрудель', 'Слоеный десерт с яблоками и корицей', 430),
        ('Десерты', 'Ванильный эклер', 'Заварное пирожное с ванильным кремом', 290),
        ('Десерты', 'Шоколадный брауни', 'Шоколадный пирог с орехами', 390),

        ('Напитки', 'Эспрессо', 'Классический крепкий кофе', 180),
        ('Напитки', 'Капучино', 'Эспрессо с молочной пеной', 250),
        ('Напитки', 'Латте', 'Кофе с большим количеством молока', 290),
        ('Напитки', 'Черный чай', 'Классический черный листовой чай', 190),
        ('Напитки', 'Зеленый чай', 'Зеленый листовой чай', 190),
        ('Напитки', 'Домашний лимонад', 'Освежающий лимонад собственного приготовления', 290),
        ('Напитки', 'Ягодный морс', 'Морс из сезонных ягод', 220),
        ('Напитки', 'Апельсиновый сок', 'Свежевыжатый апельсиновый сок', 350),
        ('Напитки', 'Газированная вода', 'Питьевая газированная вода', 150),
        ('Напитки', 'Молочный коктейль', 'Молочный коктейль с ванилью', 320)
)
INSERT INTO menu_items (
    category_id,
    name,
    description,
    current_price,
    is_available
)
SELECT
    c.category_id,
    d.name,
    d.description,
    d.price,
    true
FROM dishes d
JOIN menu_categories c ON c.name = d.category_name;

INSERT INTO restaurant_menu_items (
    restaurant_id,
    menu_item_id,
    current_price,
    is_available
)
SELECT
    r.restaurant_id,
    m.menu_item_id,
    ROUND(m.current_price * CASE r.name
            WHEN 'Ресторан № 1' THEN 1.00
            WHEN 'Ресторан «Центральный»' THEN 1.3
            WHEN 'Ресторан «Северный»' THEN 1.15
            WHEN 'Ресторан «Петербургский»' THEN 1.07
            WHEN 'Ресторан «Казанский»' THEN 0.98
            ELSE 1.00
        END,
        2
    ),
    true
FROM restaurants r
CROSS JOIN menu_items m
ON CONFLICT (restaurant_id, menu_item_id) DO NOTHING;


-- Гости
WITH name_lists AS (
    SELECT
        ARRAY[
            'Александр', 'Алексей', 'Андрей', 'Антон',
            'Артём', 'Борис', 'Вадим', 'Виктор',
            'Владимир', 'Глеб', 'Даниил', 'Денис',
            'Дмитрий', 'Егор', 'Иван', 'Кирилл',
            'Максим', 'Михаил', 'Никита', 'Олег'
        ]::text[] AS male_names,

        ARRAY[
            'Алина', 'Анастасия', 'Анна', 'Арина',
            'Валерия', 'Вера', 'Виктория', 'Дарья',
            'Екатерина', 'Елена', 'Ирина', 'Ксения',
            'Мария', 'Наталья', 'Ольга', 'Полина',
            'Светлана', 'Софья', 'Татьяна', 'Юлия'
        ]::text[] AS female_names,

        ARRAY[
            'Иванов', 'Петров', 'Смирнов', 'Соколов',
            'Кузнецов', 'Попов', 'Лебедев', 'Козлов',
            'Новиков', 'Морозов', 'Волков', 'Соловьёв',
            'Васильев', 'Зайцев', 'Павлов', 'Семёнов',
            'Голубев', 'Виноградов', 'Богданов',
            'Воробьёв', 'Фёдоров', 'Михайлов',
            'Беляев', 'Тарасов', 'Орлов'
        ]::text[] AS male_surnames,

        ARRAY[
            'Иванова', 'Петрова', 'Смирнова', 'Соколова',
            'Кузнецова', 'Попова', 'Лебедева', 'Козлова',
            'Новикова', 'Морозова', 'Волкова', 'Соловьёва',
            'Васильева', 'Зайцева', 'Павлова', 'Семёнова',
            'Голубева', 'Виноградова', 'Богданова',
            'Воробьёва', 'Фёдорова', 'Михайлова',
            'Беляева', 'Тарасова', 'Орлова'
        ]::text[] AS female_surnames
),

numbered_customers AS (
    SELECT
        gs AS customer_number,
        (gs - 1) / 2 AS person_index
    FROM generate_series(1, 1000) AS s(gs)
)

INSERT INTO customers(full_name, phone)
SELECT
    CASE
        WHEN n.customer_number % 2 = 1 THEN
            names.male_names[(n.person_index % array_length(names.male_names, 1)) + 1]
            || ' ' ||
            names.male_surnames[(n.person_index / array_length(names.male_names, 1) 
              % array_length(names.male_surnames, 1)) + 1]

        ELSE
            names.female_names[(n.person_index % array_length(names.female_names, 1)) + 1]
            || ' ' ||
            names.female_surnames[(n.person_index / array_length(names.female_names, 1)
              % array_length(names.female_surnames, 1)) + 1]
    END,
    '+79' || lpad(n.customer_number::text, 9, '0')
FROM numbered_customers n
CROSS JOIN name_lists names;


-- Заказы
WITH restaurant_numbers AS (
    SELECT
        restaurant_id,
        ROW_NUMBER() OVER (ORDER BY restaurant_id) AS restaurant_no
    FROM restaurants
),

waiter_numbers AS (
    SELECT
        employee_id,
        restaurant_id,
        ROW_NUMBER() OVER (
            PARTITION BY restaurant_id
            ORDER BY employee_id
        ) AS waiter_no
    FROM employees
    WHERE job_title = 'Официант'
),

customer_numbers AS (
    SELECT
        customer_id,
        ROW_NUMBER() OVER (ORDER BY customer_id) AS customer_no
    FROM customers
),

generated_orders AS (
    SELECT
        gs AS order_no,
        1 + ((gs - 1) % 5) AS restaurant_no,
        1 + (((gs - 1) / 5) % 20) AS table_number,
        1 + (((gs - 1) / 5) % 5) AS waiter_no,
        1 + ((gs - 1) % 1000) AS customer_no
    FROM generate_series(1, 1500) AS s(gs)
)

INSERT INTO orders (
    order_number,
    table_id,
    employee_id,
    customer_id,
    opened_at,
    closed_at,
    status
)

SELECT
    'SEED-' || g.order_no,
    t.table_id,
    e.employee_id,
    c.customer_id,
    now() - interval '2 hours' - ((g.order_no - 1)::double precision / 1499) * interval '90 days',
    NULL,
    'open'
FROM generated_orders g
JOIN restaurant_numbers r ON r.restaurant_no = g.restaurant_no
JOIN dining_tables t
    ON t.restaurant_id = r.restaurant_id
    AND t.table_number = g.table_number
JOIN waiter_numbers e
    ON e.restaurant_id = r.restaurant_id
    AND e.waiter_no = g.waiter_no
JOIN customer_numbers c ON c.customer_no = g.customer_no;


-- Состав заказов
WITH available_offers AS (
    SELECT
        restaurant_id,
        menu_item_id,
        restaurant_menu_item_id,
        current_price,

        ROW_NUMBER() OVER (
            PARTITION BY restaurant_id
            ORDER BY menu_item_id
        ) AS offer_no,

        COUNT(*) OVER (
            PARTITION BY restaurant_id
        ) AS offer_count

    FROM restaurant_menu_items
    WHERE is_available = true
)

INSERT INTO order_items (
    order_id,
    line_number,
    menu_item_id,
    restaurant_menu_item_id,
    quantity,
    unit_price
)

SELECT
    o.order_id,
    line.line_number::smallint,
    offer.menu_item_id,
    offer.restaurant_menu_item_id,

    (1 + ((o.order_id + line.line_number) % 3))::smallint,

    offer.current_price

FROM orders o
JOIN dining_tables t ON t.table_id = o.table_id
CROSS JOIN LATERAL generate_series(1::bigint, 1 + (o.order_id % 5)) AS line(line_number)
JOIN available_offers offer
    ON offer.restaurant_id = t.restaurant_id
    AND offer.offer_no = 1 + ((o.order_id * 7 + line.line_number * 3) % offer.offer_count);


-- Платежи
WITH order_totals AS (
    SELECT
        o.order_id,
        o.order_number,
        o.opened_at,
        SUBSTRING(o.order_number FROM 6)::integer AS seed_no,
        SUM(oi.quantity * oi.unit_price) AS order_total

    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_number LIKE 'SEED-%'
    GROUP BY o.order_id, o.order_number, o.opened_at
)

INSERT INTO payments (
    order_id,
    amount,
    method,
    paid_at,
    status
)

SELECT
    order_id,
    order_total,

    CASE seed_no % 3
        WHEN 0 THEN 'card'
        WHEN 1 THEN 'cash'
        ELSE 'online'
    END,

    CASE
        WHEN seed_no % 10 = 8 THEN opened_at + interval '5 minutes'
        ELSE opened_at + interval '30 minutes'
    END,

    CASE
        WHEN seed_no % 10 = 8 THEN 'failed'
        ELSE 'successful'
    END

FROM order_totals
WHERE seed_no % 10 <> 9;

UPDATE payments p
SET status = 'refunded'
FROM orders o
WHERE o.order_id = p.order_id
  AND o.order_number LIKE 'SEED-%'
  AND SUBSTRING(o.order_number FROM 6)::integer % 10 = 7
  AND p.status = 'successful';

-- Обновление статусов заказов
UPDATE orders
SET
    status = CASE
        WHEN SUBSTRING(order_number FROM 6)::integer % 10 BETWEEN 0 AND 6 THEN 'completed'

        WHEN SUBSTRING(order_number FROM 6)::integer % 10 IN (7, 8) THEN 'cancelled'

        ELSE 'open'
    END,

    closed_at = CASE
        WHEN SUBSTRING(order_number FROM 6)::integer % 10 BETWEEN 0 AND 6
            THEN opened_at + interval '90 minutes'

        WHEN SUBSTRING(order_number FROM 6)::integer % 10 = 7
            THEN opened_at + interval '60 minutes'

        WHEN SUBSTRING(order_number FROM 6)::integer % 10 = 8
            THEN opened_at + interval '15 minutes'

        ELSE NULL
    END
WHERE order_number LIKE 'SEED-%';


-- Бронирование
WITH params AS (
    SELECT
        (SELECT COUNT(*)::integer FROM restaurants WHERE is_active = true) AS restaurant_count,
        (SELECT COUNT(*)::integer FROM customers) AS customer_count
),

restaurant_numbers AS (
    SELECT
        restaurant_id,
        ROW_NUMBER() OVER (
            ORDER BY restaurant_id
        ) AS restaurant_no
    FROM restaurants
    WHERE is_active = true
),

customer_numbers AS (
    SELECT
        customer_id,
        ROW_NUMBER() OVER (
            ORDER BY customer_id
        ) AS customer_no
    FROM customers
),

generated_reservations AS (
    SELECT
        gs AS reservation_no,
        1 + ((gs - 1) % p.restaurant_count) AS restaurant_no,
        1 + (((gs - 1) / p.restaurant_count) % 20) AS table_number,
        1 + ((gs - 1) % p.customer_count) AS customer_no,
        (((gs - 1) / p.restaurant_count) % 20) - 20 + ((gs - 1) / (p.restaurant_count * 20)) * 30 AS day_offset
    FROM generate_series(1, 120) AS s(gs)
    CROSS JOIN params p
),

reservation_rows AS (
    SELECT
        t.table_id,
        c.customer_id,

        date_trunc('day', current_timestamp)
            + g.day_offset * interval '1 day'
            + (12 + (g.restaurant_no - 1) * 2) * interval '1 hour' AS starts_at,

        LEAST(
            t.seats,
            2 + (g.reservation_no % 4)
        )::smallint AS guest_count,

        CASE
            WHEN g.day_offset < 0
                 AND g.reservation_no % 5 = 0
                THEN 'cancelled'

            WHEN g.day_offset < 0
                THEN 'completed'

            WHEN g.reservation_no % 5 = 0
                THEN 'cancelled'

            WHEN g.reservation_no % 5 = 1
                THEN 'pending'

            ELSE 'confirmed'
        END AS status

    FROM generated_reservations g

    JOIN restaurant_numbers r ON r.restaurant_no = g.restaurant_no

    JOIN dining_tables t
        ON t.restaurant_id = r.restaurant_id
        AND t.table_number = g.table_number
        AND t.is_active = true

    JOIN customer_numbers c
        ON c.customer_no = g.customer_no
)

INSERT INTO reservations (
    table_id,
    customer_id,
    starts_at,
    ends_at,
    guest_count,
    status,
    created_at
)
SELECT
    table_id,
    customer_id,
    starts_at,
    starts_at + interval '2 hours',
    guest_count,
    status,

    LEAST(
        current_timestamp,
        starts_at - interval '1 day'
    )
FROM reservation_rows;


REFRESH MATERIALIZED VIEW mv_daily_restaurant_metrics;
ANALYZE;
