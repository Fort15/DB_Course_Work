BEGIN;

SET search_path = restaurant, public;

-- Создание заказа вместе с первой позицией
CREATE OR REPLACE FUNCTION create_order_with_item(
    p_table_id bigint,
    p_employee_id bigint,
    p_customer_id bigint,
    p_reservation_id bigint,
    p_offer_id bigint,
    p_quantity integer
)
RETURNS TABLE (
    created_order_id bigint,
    created_order_number varchar(30),
    created_line_number smallint
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_id bigint;
    v_order_number varchar(30);
    v_line_number smallint;
BEGIN
    -- 1. Создаём заказ
    INSERT INTO orders (
        order_number,
        table_id,
        employee_id,
        customer_id,
        reservation_id
    )
    VALUES (
        'ORD-' || nextval('order_number_seq'),
        p_table_id,
        p_employee_id,
        p_customer_id,
        p_reservation_id
    )
    RETURNING orders.order_id, orders.order_number
    INTO v_order_id, v_order_number;

    -- 2. Добавляем первое блюдо
    v_line_number := add_order_item(
        v_order_id,
        p_offer_id,
        p_quantity
    );

    -- 3. Возвращаем результат
    RETURN QUERY
    SELECT v_order_id, v_order_number, v_line_number;
END;
$$;

COMMIT;
