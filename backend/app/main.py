import logging
from datetime import date
from typing import Literal

from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.responses import JSONResponse
from psycopg import DatabaseError, OperationalError, sql

from .db import get_connection
from .schemas import (
    CompleteOrder, CustomerCreate, DiningTableCreate, MenuOfferCreate,
    MenuOfferUpdate, OrderCreate, OrderItemCreate, OrderWithItemCreate,
    ReservationCreate, RestaurantCreate,
)

app = FastAPI(
    title="Restaurant network API",
    description="Бронирование, обслуживание гостей и отчёты сети ресторанов.",
    version="0.2.0",
    responses={
        409: {"description": "Конфликт данных или бизнес-правил"},
        503: {"description": "PostgreSQL временно недоступен"},
    },
)
logger = logging.getLogger(__name__)


@app.exception_handler(DatabaseError)
def database_error(_request: Request, exc: DatabaseError):
    code = exc.sqlstate or ""
    if code.startswith("23") or code in {"P0001", "40001", "40P01"}:
        detail = {
            "23505": "A record with the same unique values already exists",
            "23503": "A related record is missing or still in use",
            "23P01": "The table is already booked for this interval",
        }.get(code, "Operation conflicts with a database rule")
        # The project's PL/pgSQL functions raise fixed business messages.
        if code == "P0001":
            detail = exc.diag.message_primary
        return JSONResponse(status_code=409, content={"detail": detail})
    if code.startswith("22"):
        return JSONResponse(status_code=422, content={"detail": "Invalid value for the database"})
    logger.error("Database request failed (%s)", code or type(exc).__name__)
    if code.startswith("08") or (isinstance(exc, OperationalError) and not code) or code == "57P01":
        return JSONResponse(status_code=503, content={"detail": "Database unavailable"})
    return JSONResponse(status_code=500, content={"detail": "Database request failed"})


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
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("INSERT INTO restaurants(name,address,phone) VALUES (%s,%s,%s) RETURNING restaurant_id,name,address,phone", (payload.name, payload.address, payload.phone))
        return cursor.fetchone()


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
def list_customers(
    limit: int = Query(20, ge=1, le=100),
    offset: int = Query(0, ge=0),
    phone: str | None = Query(None, pattern=r"^\+[0-9]{10,15}$"),
    sort_by: Literal["customer_id", "full_name"] = "customer_id",
    direction: Literal["asc", "desc"] = "asc",
):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            sql.SQL("""SELECT customer_id, full_name, phone FROM customers
                       WHERE (%s::text IS NULL OR phone = %s)
                       ORDER BY {} {}, customer_id LIMIT %s OFFSET %s""").format(
                sql.Identifier(sort_by), sql.SQL(direction),
            ),
            (phone, phone, limit, offset),
        )
        return cursor.fetchall()


@app.post("/customers", status_code=201)
def create_customer(payload: CustomerCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("INSERT INTO customers(full_name,phone) VALUES (%s,%s) RETURNING customer_id,full_name,phone", (payload.full_name, payload.phone))
        return cursor.fetchone()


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


@app.get("/menu", tags=["Меню"])
def list_menu(restaurant_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT rmi.restaurant_menu_item_id, m.menu_item_id, c.name AS category, m.name, m.description,
                      rmi.current_price, rmi.is_available
                 FROM restaurant_menu_items rmi
                 JOIN menu_items m USING (menu_item_id)
                 JOIN menu_categories c USING (category_id)
                WHERE rmi.restaurant_id = %s
                ORDER BY c.name, m.name""",
            (restaurant_id,),
        )
        return cursor.fetchall()


@app.get("/menu/catalog", tags=["Меню"])
def list_catalog(limit: int = Query(50, ge=1, le=100), offset: int = Query(0, ge=0)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT m.menu_item_id, c.name AS category, m.name, m.description
                 FROM menu_items m JOIN menu_categories c USING (category_id)
                ORDER BY m.menu_item_id LIMIT %s OFFSET %s""",
            (limit, offset),
        )
        return cursor.fetchall()


@app.post("/menu", status_code=201, tags=["Меню"], summary="Добавить блюдо каталога в меню филиала")
def create_menu_offer(payload: MenuOfferCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """INSERT INTO restaurant_menu_items (restaurant_id, menu_item_id, current_price, is_available)
               VALUES (%s, %s, %s, %s)
               RETURNING restaurant_menu_item_id, restaurant_id, menu_item_id, current_price, is_available""",
            (payload.restaurant_id, payload.menu_item_id, payload.current_price, payload.is_available),
        )
        return cursor.fetchone()


@app.patch("/menu/{offer_id}", tags=["Меню"], summary="Изменить цену и доступность блюда")
def update_menu_offer(offer_id: int, payload: MenuOfferUpdate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """UPDATE restaurant_menu_items SET current_price = %s, is_available = %s
                WHERE restaurant_menu_item_id = %s
                RETURNING restaurant_menu_item_id, restaurant_id, menu_item_id, current_price, is_available""",
            (payload.current_price, payload.is_available, offer_id),
        )
        row = cursor.fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Menu offer not found")
        return row


@app.delete("/menu/{offer_id}", status_code=204, tags=["Меню"], summary="Снять блюдо с продажи")
def disable_menu_offer(offer_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """UPDATE restaurant_menu_items SET is_available = false
                WHERE restaurant_menu_item_id = %s RETURNING restaurant_menu_item_id""",
            (offer_id,),
        )
        if cursor.fetchone() is None:
            raise HTTPException(status_code=404, detail="Menu offer not found")


@app.get("/employees", tags=["Заказы"], summary="Найти сотрудника филиала для заказа")
def list_employees(restaurant_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT employee_id, full_name, job_title FROM employees
                WHERE restaurant_id = %s ORDER BY full_name, employee_id""",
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
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("""INSERT INTO dining_tables(restaurant_id,table_number,seats) VALUES(%s,%s,%s)
                          RETURNING table_id,restaurant_id,table_number,seats,is_active""", (payload.restaurant_id, payload.table_number, payload.seats))
        return cursor.fetchone()


@app.patch("/tables/{table_id}")
def update_table(table_id: int, payload: DiningTableCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("""UPDATE dining_tables SET restaurant_id=%s,table_number=%s,seats=%s WHERE table_id=%s
                          RETURNING table_id,restaurant_id,table_number,seats,is_active""", (payload.restaurant_id, payload.table_number, payload.seats, table_id))
        row = cursor.fetchone()
        if row is None:
            raise HTTPException(status_code=404, detail="Table not found")
        return row


@app.delete("/tables/{table_id}", status_code=204)
def deactivate_table(table_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("UPDATE dining_tables SET is_active=false WHERE table_id=%s AND is_active RETURNING table_id", (table_id,))
        if cursor.fetchone() is None:
            raise HTTPException(status_code=404, detail="Active table not found")


@app.post("/reservations", status_code=201, tags=["Бронирования"], summary="Забронировать столик")
def create_reservation(payload: ReservationCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            "SELECT * FROM create_reservation(%s, %s, %s, %s, %s, %s::bigint)",
            (payload.restaurant_id, payload.customer_id, payload.starts_at, payload.ends_at, payload.guest_count, payload.table_id),
        )
        return cursor.fetchone()


@app.get("/reservations", tags=["Бронирования"])
def list_reservations(restaurant_id: int, limit: int = Query(20, ge=1, le=100), offset: int = Query(0, ge=0)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT r.reservation_id, t.table_number, r.starts_at, r.ends_at, r.guest_count, r.status,
                      c.full_name AS customer_name
                 FROM reservations r
                 JOIN dining_tables t USING (table_id)
                 LEFT JOIN customers c USING (customer_id)
                WHERE t.restaurant_id = %s
                ORDER BY r.starts_at DESC, r.reservation_id DESC LIMIT %s OFFSET %s""",
            (restaurant_id, limit, offset),
        )
        return cursor.fetchall()


@app.patch("/reservations/{reservation_id}/cancel", tags=["Бронирования"])
def cancel_reservation(reservation_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("""UPDATE reservations SET status='cancelled' WHERE reservation_id=%s
                          AND status IN ('pending','confirmed') RETURNING reservation_id,status""", (reservation_id,))
        row = cursor.fetchone()
        if row is None:
            raise HTTPException(status_code=409, detail="Reservation cannot be cancelled")
        return row


@app.post("/orders", status_code=201, tags=["Заказы"], summary="Открыть заказ без позиций")
def create_order(payload: OrderCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """INSERT INTO orders (order_number, table_id, employee_id, customer_id, reservation_id)
               VALUES ('ORD-' || nextval('order_number_seq'), %s, %s, %s, %s)
               RETURNING order_id, order_number, status, opened_at""",
            (payload.table_id, payload.employee_id, payload.customer_id, payload.reservation_id),
        )
        return cursor.fetchone()


@app.post("/orders/with-item", status_code=201, tags=["Заказы"], summary="Атомарно открыть заказ с первым блюдом")
def create_order_with_item(payload: OrderWithItemCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT created_order_id AS order_id, created_order_number AS order_number,
                      created_line_number AS line_number
                 FROM create_order_with_item(%s, %s, %s, %s, %s, %s)""",
            (payload.table_id, payload.employee_id, payload.customer_id, payload.reservation_id,
             payload.restaurant_menu_item_id, payload.quantity),
        )
        return cursor.fetchone()


@app.get("/orders", tags=["Заказы"])
def list_orders(restaurant_id: int, status: str | None = None, limit: int = Query(20, ge=1, le=100), offset: int = Query(0, ge=0)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT o.order_id,o.order_number,o.status,o.opened_at,o.closed_at,v.total
                 FROM orders o JOIN dining_tables t USING(table_id) JOIN vw_order_totals v USING(order_id)
                WHERE t.restaurant_id=%s AND (%s::varchar IS NULL OR o.status=%s)
                ORDER BY o.opened_at DESC, o.order_id DESC LIMIT %s OFFSET %s""",
            (restaurant_id, status, status, limit, offset),
        )
        return cursor.fetchall()


@app.post("/orders/{order_id}/items", status_code=201, tags=["Заказы"])
def add_order_item(order_id: int, payload: OrderItemCreate):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            "SELECT add_order_item(%s, %s, %s) AS line_number",
            (order_id, payload.restaurant_menu_item_id, payload.quantity),
        )
        return cursor.fetchone()


@app.post("/orders/{order_id}/complete", tags=["Заказы"], summary="Принять оплату и закрыть заказ")
def complete_order(order_id: int, payload: CompleteOrder):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute("SELECT * FROM complete_order(%s, %s, %s)", (order_id, payload.amount, payload.method))
        return cursor.fetchone()


@app.get("/reports/revenue", tags=["Отчёты"], summary="Дневная выручка по последнему снимку")
def revenue_report(date_from: date, date_to: date):
    if date_to <= date_from:
        raise HTTPException(status_code=422, detail="date_to must be later than date_from")
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT * FROM mv_daily_restaurant_metrics
                WHERE metric_date >= %s::date AND metric_date < %s::date
                ORDER BY metric_date, restaurant_id""",
            (date_from, date_to),
        )
        return cursor.fetchall()


@app.get("/reports/popular-items", tags=["Отчёты"])
def popular_items(restaurant_id: int, limit: int = Query(10, ge=1, le=50)):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT m.name,SUM(oi.quantity) AS portions
                 FROM orders o JOIN dining_tables t USING(table_id) JOIN order_items oi USING(order_id)
                 JOIN restaurant_menu_items rmi USING(restaurant_menu_item_id)
                 JOIN menu_items m USING(menu_item_id)
                WHERE t.restaurant_id=%s AND o.status='completed'
                GROUP BY m.menu_item_id,m.name ORDER BY portions DESC,m.name LIMIT %s""",
            (restaurant_id, limit),
        )
        return cursor.fetchall()


@app.get("/reports/payments", tags=["Отчёты"], summary="Успешные платежи филиала по способу оплаты")
def payment_report(restaurant_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT p.method, COUNT(*) AS payment_count, SUM(p.amount) AS amount
                 FROM payments p JOIN orders o USING (order_id) JOIN dining_tables t USING (table_id)
                WHERE t.restaurant_id = %s AND p.status = 'successful'
                GROUP BY p.method ORDER BY p.method""",
            (restaurant_id,),
        )
        return cursor.fetchall()


@app.get("/reports/reservations", tags=["Отчёты"], summary="Брони и количество гостей по статусам")
def reservation_report(restaurant_id: int):
    with get_connection() as connection, connection.cursor() as cursor:
        cursor.execute(
            """SELECT status, COUNT(*) AS reservation_count, SUM(guest_count) AS guests
                 FROM vw_reservation_summary WHERE restaurant_id = %s
                GROUP BY status ORDER BY status""",
            (restaurant_id,),
        )
        return cursor.fetchall()
