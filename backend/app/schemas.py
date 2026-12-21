from datetime import datetime
from decimal import Decimal
from typing import Self

from pydantic import AwareDatetime, BaseModel, Field, model_validator


class ReservationCreate(BaseModel):
    restaurant_id: int
    table_id: int | None = None
    customer_id: int | None = None
    starts_at: AwareDatetime
    ends_at: AwareDatetime
    guest_count: int = Field(gt=0, le=20)

    @model_validator(mode="after")
    def check_interval(self) -> Self:
        if self.ends_at <= self.starts_at:
            raise ValueError("ends_at must be later than starts_at")
        return self


class OrderCreate(BaseModel):
    table_id: int
    employee_id: int
    customer_id: int | None = None
    reservation_id: int | None = None


class OrderItemCreate(BaseModel):
    restaurant_menu_item_id: int
    quantity: int = Field(gt=0, le=100)


class OrderWithItemCreate(OrderCreate, OrderItemCreate):
    pass


class CompleteOrder(BaseModel):
    amount: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    method: str = Field(pattern="^(cash|card|online)$")


class CustomerCreate(BaseModel):
    full_name: str = Field(min_length=1, max_length=120)
    phone: str = Field(pattern=r"^\+[0-9]{10,15}$")


class RestaurantCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    address: str = Field(min_length=1, max_length=250)
    phone: str = Field(pattern=r"^\+[0-9]{10,15}$")


class DiningTableCreate(BaseModel):
    restaurant_id: int
    table_number: int = Field(gt=0, le=999)
    seats: int = Field(ge=1, le=20)


class MenuOfferUpdate(BaseModel):
    current_price: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    is_available: bool = True


class MenuOfferCreate(MenuOfferUpdate):
    restaurant_id: int = Field(gt=0)
    menu_item_id: int = Field(gt=0)
