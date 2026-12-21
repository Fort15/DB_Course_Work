import json
import os
import unittest
from concurrent.futures import ThreadPoolExecutor
from decimal import Decimal
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import Request, urlopen
from uuid import uuid4


BASE_URL = os.environ.get("API_BASE_URL", "http://127.0.0.1:8000")


def request(method, path, body=None, **query):
    if query:
        path += "?" + urlencode(query)
    data = None if body is None else json.dumps(body).encode()
    req = Request(BASE_URL + path, data=data, method=method, headers={"Content-Type": "application/json"})
    try:
        with urlopen(req, timeout=15) as response:
            return response.status, response.read()
    except HTTPError as exc:
        with exc:
            return exc.code, exc.read()


class APIIntegrationTests(unittest.TestCase):
    def call(self, method, path, expected=200, body=None, **query):
        status, content = request(method, path, body, **query)
        self.assertEqual(status, expected, content.decode())
        return json.loads(content, parse_float=Decimal) if content else None

    def new_restaurant(self):
        token = uuid4()
        body = {
            "name": f"API test {token.hex}",
            "address": "Тестовый адрес",
            "phone": f"+79{token.int % 10**12:012}",
        }
        result = self.call("POST", "/restaurants", 201, body)
        restaurant_id = result["restaurant_id"]
        self.addCleanup(self.call, "DELETE", f"/restaurants/{restaurant_id}", 204)
        return restaurant_id, body

    def test_swagger_and_validation(self):
        self.assertEqual(self.call("GET", "/health"), {"ok": 1})
        status, page = request("GET", "/docs")
        self.assertEqual(status, 200)
        self.assertIn(b"Swagger UI", page)
        paths = self.call("GET", "/openapi.json")["paths"]
        for path in ("/reservations", "/orders/with-item", "/reports/payments"):
            self.assertIn(path, paths)
        self.call("POST", "/customers", 422, {"full_name": "Гость", "phone": "123"})
        self.call("GET", "/customers", 422, limit=101)
        self.call("GET", "/customers", 422, sort_by="phone")
        self.call("GET", "/reports/revenue", 422, date_from="2025-02-01", date_to="2025-01-01")

    def test_customer_crud_and_collection_controls(self):
        payload = {"full_name": "Тестовый гость", "phone": f"+78{uuid4().int % 10**12:012}"}
        customer = self.call("POST", "/customers", 201, payload)
        path = f"/customers/{customer['customer_id']}"
        self.call("POST", "/customers", 409, payload)
        payload["full_name"] = "Обновлённый гость"
        updated = self.call("PATCH", path, 200, payload)
        self.assertEqual(self.call("GET", "/customers", phone=payload["phone"]), [updated])
        self.assertEqual(self.call("GET", "/customers", phone=payload["phone"], offset=1), [])
        newest = self.call("GET", "/customers", limit=1, direction="desc")
        self.assertEqual(newest, [updated])
        self.call("DELETE", path, 204)
        self.assertEqual(self.call("GET", "/customers", phone=payload["phone"]), [])
        self.call("PATCH", path, 404, payload)

    def test_restaurant_table_and_menu_crud(self):
        restaurant_id, restaurant = self.new_restaurant()
        restaurant["address"] = "Новый адрес"
        updated = self.call("PATCH", f"/restaurants/{restaurant_id}", 200, restaurant)
        self.assertEqual(updated["address"], restaurant["address"])
        table_body = {"restaurant_id": restaurant_id, "table_number": 1, "seats": 4}
        table = self.call("POST", "/tables", 201, table_body)
        self.call("POST", "/tables", 409, table_body)
        table_body["seats"] = 6
        path = f"/tables/{table['table_id']}"
        self.assertEqual(self.call("PATCH", path, 200, table_body)["seats"], 6)
        self.call("DELETE", path, 204)
        self.assertFalse(self.call("GET", "/tables", restaurant_id=restaurant_id)[0]["is_active"])

        dish = self.call("GET", "/menu/catalog", limit=1)[0]
        offer = {"restaurant_id": restaurant_id, "menu_item_id": dish["menu_item_id"], "current_price": "125.50"}
        created = self.call("POST", "/menu", 201, offer)
        self.call("POST", "/menu", 409, offer)
        path = f"/menu/{created['restaurant_menu_item_id']}"
        updated = self.call("PATCH", path, 200, {"current_price": "140.25", "is_available": True})
        self.assertEqual(Decimal(updated["current_price"]), Decimal("140.25"))
        self.call("DELETE", path, 204)
        self.assertFalse(self.call("GET", "/menu", restaurant_id=restaurant_id)[0]["is_available"])

    def test_reservation_conflict_cancel_and_report(self):
        restaurant_id, _ = self.new_restaurant()
        table = self.call("POST", "/tables", 201, {"restaurant_id": restaurant_id, "table_number": 1, "seats": 4})
        payload = {
            "restaurant_id": restaurant_id, "table_id": table["table_id"], "guest_count": 3,
            "starts_at": "2032-05-01T18:00:00+03:00", "ends_at": "2032-05-01T20:00:00+03:00",
        }
        self.call("POST", "/reservations", 422, {**payload, "ends_at": payload["starts_at"]})
        self.call("POST", "/reservations", 409, {**payload, "guest_count": 5})
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(lambda _: request("POST", "/reservations", payload), range(2)))
        self.assertEqual(sorted(status for status, _ in results), [201, 409], results)
        created = next(json.loads(body) for status, body in results if status == 201)
        self.call("POST", "/reservations", 409, payload)
        self.call("PATCH", f"/reservations/{created['reservation_id']}/cancel")
        self.call("POST", "/reservations", 201, payload)
        self.assertEqual(self.call("GET", "/reports/reservations", restaurant_id=restaurant_id), [
            {"status": "cancelled", "reservation_count": 1, "guests": 3},
            {"status": "confirmed", "reservation_count": 1, "guests": 3},
        ])

    def test_order_rollback_payment_and_reports(self):
        restaurant_id = next(r["restaurant_id"] for r in self.call("GET", "/restaurants")
                             if r["name"] == "Ресторан № 1")
        table = self.call("GET", "/tables", restaurant_id=restaurant_id)[0]
        employee = self.call("GET", "/employees", restaurant_id=restaurant_id)[0]
        offer = next(o for o in self.call("GET", "/menu", restaurant_id=restaurant_id) if o["is_available"])
        payload = {
            "table_id": table["table_id"], "employee_id": employee["employee_id"],
            "restaurant_menu_item_id": offer["restaurant_menu_item_id"], "quantity": 2,
        }
        query = {"restaurant_id": restaurant_id}
        open_orders = self.call("GET", "/orders", status="open", **query)
        self.call("POST", "/orders/with-item", 409, {**payload, "restaurant_menu_item_id": 0})
        self.assertEqual(self.call("GET", "/orders", status="open", **query), open_orders)
        created = self.call("POST", "/orders/with-item", 201, payload)
        order_id = created["order_id"]
        self.assertEqual(created["line_number"], 1)
        added = self.call("POST", f"/orders/{order_id}/items", 201, {**payload, "quantity": 1})
        self.assertEqual(added["line_number"], 2)
        total = Decimal(offer["current_price"]) * 3

        payments = self.call("GET", "/reports/payments", **query)
        popular = self.call("GET", "/reports/popular-items", limit=50, **query)
        complete = f"/orders/{order_id}/complete"
        self.call("POST", complete, 409, {"amount": str(total + 1), "method": "card"})
        order = next(o for o in self.call("GET", "/orders", status="open", **query) if o["order_id"] == order_id)
        self.assertEqual(Decimal(order["total"]), total)
        self.assertEqual(self.call("GET", "/reports/payments", **query), payments)
        result = self.call("POST", complete, 200, {"amount": str(total), "method": "card"})
        self.assertEqual(result["status"], "completed")
        self.assertEqual(Decimal(result["total"]), total)
        self.call("POST", complete, 409, {"amount": str(total), "method": "card"})

        old_card = next((p for p in payments if p["method"] == "card"), {"amount": 0, "payment_count": 0})
        new_card = next(p for p in self.call("GET", "/reports/payments", **query) if p["method"] == "card")
        self.assertEqual(new_card["payment_count"], old_card["payment_count"] + 1)
        self.assertEqual(Decimal(new_card["amount"]), Decimal(old_card["amount"]) + total)
        old_portions = next((p["portions"] for p in popular if p["name"] == offer["name"]), 0)
        new_portions = next(p["portions"] for p in self.call("GET", "/reports/popular-items", limit=50, **query)
                            if p["name"] == offer["name"])
        self.assertEqual(new_portions, old_portions + 3)
