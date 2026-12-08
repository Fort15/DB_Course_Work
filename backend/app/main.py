from fastapi import FastAPI, HTTPException, Query
from psycopg import errors

from .db import get_connection
from .schemas import CompleteOrder, CustomerCreate, DiningTableCreate, OrderCreate, OrderItemCreate, ReservationCreate, RestaurantCreate

app = FastAPI(title="Restaurant network API", version="0.1.0")


def database_error(exc: Exception) -> HTTPException:
    return HTTPException(status_code=409, detail=str(exc).split("\n")[0])


@app.get("/health")
def health():
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("SELECT 1 AS ok")
        return cursor.fetchone()


@app.get("/restaurants")
def list_restaurants():
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("SELECT restaurant_id, name, address, phone FROM restaurants WHERE is_active ORDER BY name")
        return cursor.fetchall()


@app.post("/restaurants", status_code=201)
def create_restaurant(payload: RestaurantCreate):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute("INSERT INTO restaurants(name,address,phone) VALUES (%s,%s,%s) RETURNING restaurant_id,name,address,phone", (payload.name, payload.address, payload.phone))
            return cursor.fetchone()
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.patch("/restaurants/{restaurant_id}")
def update_restaurant(restaurant_id: int, payload: RestaurantCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("""UPDATE restaurants SET name=%s,address=%s,phone=%s WHERE restaurant_id=%s
                          RETURNING restaurant_id,name,address,phone,is_active""", (payload.name, payload.address, payload.phone, restaurant_id))
        row = cursor.fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Restaurant not found")
        return row


@app.delete("/restaurants/{restaurant_id}", status_code=204)
def deactivate_restaurant(restaurant_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("UPDATE restaurants SET is_active=false WHERE restaurant_id=%s AND is_active RETURNING restaurant_id", (restaurant_id,))
        if cursor.fetchone() is None:
            raise HTTPException(status_code=404, detail="Active restaurant not found")


@app.get("/customers")
def list_customers(limit: int = Query(20, ge=1, le=100), offset: int = Query(0, ge=0)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("SELECT customer_id,full_name,phone FROM customers ORDER BY customer_id LIMIT %s OFFSET %s", (limit, offset))
        return cursor.fetchall()


@app.post("/customers", status_code=201)
def create_customer(payload: CustomerCreate):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute("INSERT INTO customers(full_name,phone) VALUES (%s,%s) RETURNING customer_id,full_name,phone", (payload.full_name, payload.phone))
            return cursor.fetchone()
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.patch("/customers/{customer_id}")
def update_customer(customer_id: int, payload: CustomerCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("UPDATE customers SET full_name=%s,phone=%s WHERE customer_id=%s RETURNING customer_id,full_name,phone", (payload.full_name, payload.phone, customer_id))
        row = cursor.fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Customer not found")
        return row


@app.delete("/customers/{customer_id}", status_code=204)
def delete_customer(customer_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("DELETE FROM customers WHERE customer_id=%s RETURNING customer_id", (customer_id,))
        if cursor.fetchone() is None:
            raise HTTPException(status_code=404, detail="Customer not found")


@app.get("/menu")
def list_menu(restaurant_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT rmi.restaurant_menu_item_id, c.name AS category, m.name, m.description,
                      rmi.current_price, rmi.is_available
                 FROM restaurant_menu_items rmi
                 JOIN menu_items m USING (menu_item_id)
                 JOIN menu_categories c USING (category_id)
                WHERE rmi.restaurant_id = %s
                ORDER BY c.name, m.name""",
            (restaurant_id,),
        )
        return cursor.fetchall()


@app.get("/tables")
def list_tables(restaurant_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("""SELECT table_id,table_number,seats,is_active FROM dining_tables
                          WHERE restaurant_id=%s ORDER BY table_number""", (restaurant_id,))
        return cursor.fetchall()


@app.post("/tables", status_code=201)
def create_table(payload: DiningTableCreate):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute("""INSERT INTO dining_tables(restaurant_id,table_number,seats) VALUES(%s,%s,%s)
                              RETURNING table_id,restaurant_id,table_number,seats,is_active""", (payload.restaurant_id, payload.table_number, payload.seats))
            return cursor.fetchone()
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.patch("/tables/{table_id}")
def update_table(table_id: int, payload: DiningTableCreate):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute("""UPDATE dining_tables SET restaurant_id=%s,table_number=%s,seats=%s WHERE table_id=%s
                              RETURNING table_id,restaurant_id,table_number,seats,is_active""", (payload.restaurant_id, payload.table_number, payload.seats, table_id))
            row = cursor.fetchone()
            if row is None:
                raise HTTPException(status_code=404, detail="Table not found")
            return row
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.delete("/tables/{table_id}", status_code=204)
def deactivate_table(table_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("UPDATE dining_tables SET is_active=false WHERE table_id=%s AND is_active RETURNING table_id", (table_id,))
        if cursor.fetchone() is None:
            raise HTTPException(status_code=404, detail="Active table not found")


@app.post("/reservations", status_code=201)
def create_reservation(payload: ReservationCreate):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute(
                "SELECT * FROM create_reservation(%s, %s, %s, %s, %s, %s::bigint)",
                (payload.restaurant_id, payload.customer_id, payload.starts_at, payload.ends_at, payload.guest_count, payload.table_id),
            )
            return cursor.fetchone()
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.get("/reservations")
def list_reservations(restaurant_id: int, limit: int = Query(20, ge=1, le=100), offset: int = Query(0, ge=0)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT r.reservation_id, t.table_number, r.starts_at, r.ends_at, r.guest_count, r.status,
                      c.full_name AS customer_name
                 FROM reservations r
                 JOIN dining_tables t USING (table_id)
                 LEFT JOIN customers c USING (customer_id)
                WHERE t.restaurant_id = %s
                ORDER BY r.starts_at DESC LIMIT %s OFFSET %s""",
            (restaurant_id, limit, offset),
        )
        return cursor.fetchall()


@app.patch("/reservations/{reservation_id}/cancel")
def cancel_reservation(reservation_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("""UPDATE reservations SET status='cancelled' WHERE reservation_id=%s
                          AND status IN ('pending','confirmed') RETURNING reservation_id,status""", (reservation_id,))
        row = cursor.fetchone()
        if row is None:
            raise HTTPException(status_code=409, detail="Reservation cannot be cancelled")
        return row


@app.post("/orders", status_code=201)
def create_order(payload: OrderCreate):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute(
                """INSERT INTO orders (order_number, table_id, employee_id, customer_id, reservation_id)
                   VALUES ('ORD-' || nextval('order_number_seq'), %s, %s, %s, %s)
                   RETURNING order_id, order_number, status, opened_at""",
                (payload.table_id, payload.employee_id, payload.customer_id, payload.reservation_id),
            )
            return cursor.fetchone()
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.get("/orders")
def list_orders(restaurant_id: int, status: str | None = None, limit: int = Query(20, ge=1, le=100), offset: int = Query(0, ge=0)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT o.order_id,o.order_number,o.status,o.opened_at,o.closed_at,v.total
                 FROM orders o JOIN dining_tables t USING(table_id) JOIN vw_order_totals v USING(order_id)
                WHERE t.restaurant_id=%s AND (%s::varchar IS NULL OR o.status=%s)
                ORDER BY o.opened_at DESC LIMIT %s OFFSET %s""",
            (restaurant_id, status, status, limit, offset),
        )
        return cursor.fetchall()


@app.post("/orders/{order_id}/items", status_code=201)
def add_order_item(order_id: int, payload: OrderItemCreate):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute(
                "SELECT add_order_item(%s, %s, %s) AS line_number",
                (order_id, payload.restaurant_menu_item_id, payload.quantity),
            )
            return cursor.fetchone()
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.post("/orders/{order_id}/complete")
def complete_order(order_id: int, payload: CompleteOrder):
    try:
        with get_connection() as connection, connection.cursor() as cursor:
            cursor.execute("SELECT * FROM complete_order(%s, %s, %s)", (order_id, payload.amount, payload.method))
            return cursor.fetchone()
    except errors.DatabaseError as exc:
        raise database_error(exc) from exc


@app.get("/reports/revenue")
def revenue_report(date_from: str, date_to: str):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT * FROM mv_daily_restaurant_metrics
                WHERE metric_date >= %s::date AND metric_date < %s::date
                ORDER BY metric_date, restaurant_id""",
            (date_from, date_to),
        )
        return cursor.fetchall()


@app.get("/reports/popular-items")
def popular_items(restaurant_id: int, limit: int = Query(10, ge=1, le=50)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT m.name,SUM(oi.quantity) AS portions
                 FROM orders o JOIN dining_tables t USING(table_id) JOIN order_items oi USING(order_id)
                 JOIN menu_items m USING(menu_item_id)
                WHERE t.restaurant_id=%s AND o.status='completed'
                GROUP BY m.menu_item_id,m.name ORDER BY portions DESC,m.name LIMIT %s""",
            (restaurant_id, limit),
        )
        return cursor.fetchall()
