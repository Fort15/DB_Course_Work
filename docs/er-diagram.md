# ER-диаграмма сети ресторанов

```mermaid
erDiagram
    RESTAURANTS ||--o{ EMPLOYEES : employs
    RESTAURANTS ||--o{ DINING_TABLES : contains
    RESTAURANTS ||--o{ RESTAURANT_MENU_ITEMS : offers
    CUSTOMERS o|--o{ RESERVATIONS : makes
    DINING_TABLES ||--o{ RESERVATIONS : receives
    CUSTOMERS o|--o{ ORDERS : places
    EMPLOYEES ||--o{ ORDERS : serves
    DINING_TABLES ||--o{ ORDERS : hosts
    RESERVATIONS o|--o{ ORDERS : creates
    MENU_CATEGORIES ||--o{ MENU_ITEMS : classifies
    MENU_ITEMS ||--o{ RESTAURANT_MENU_ITEMS : appears_in
    RESTAURANT_MENU_ITEMS ||--o{ ORDER_ITEMS : selected_as
    ORDERS ||--o{ ORDER_ITEMS : contains
    ORDERS ||--o{ PAYMENTS : paid_by

    RESTAURANTS {
        bigint restaurant_id PK
        varchar name UK
        varchar address
        varchar phone UK
        boolean is_active
    }
    EMPLOYEES {
        bigint employee_id PK
        bigint restaurant_id FK
        varchar full_name
        varchar personnel_number UK
        varchar job_title
    }
    DINING_TABLES {
        bigint table_id PK
        bigint restaurant_id FK
        smallint table_number
        smallint seats
        boolean is_active
    }
    CUSTOMERS {
        bigint customer_id PK
        varchar full_name
        varchar phone UK
    }
    RESERVATIONS {
        bigint reservation_id PK
        bigint table_id FK
        bigint customer_id FK
        timestamptz starts_at
        timestamptz ends_at
        smallint guest_count
        timestamptz created_at
        varchar status
    }
    MENU_CATEGORIES {
        bigint category_id PK
        varchar name UK
    }
    MENU_ITEMS {
        bigint menu_item_id PK
        bigint category_id FK
        varchar name
        text description
        numeric current_price
        boolean is_available
    }
    RESTAURANT_MENU_ITEMS {
        bigint restaurant_menu_item_id PK
        bigint restaurant_id FK
        bigint menu_item_id FK
        numeric current_price
        boolean is_available
    }
    ORDERS {
        bigint order_id PK
        varchar order_number UK
        bigint table_id FK
        bigint employee_id FK
        bigint customer_id FK
        bigint reservation_id FK
        varchar status
        timestamptz opened_at
        timestamptz closed_at
    }
    ORDER_ITEMS {
        bigint order_id PK, FK
        smallint line_number PK
        bigint restaurant_menu_item_id FK
        smallint quantity
        numeric unit_price
    }
    PAYMENTS {
        bigint payment_id PK
        bigint order_id FK
        numeric amount
        varchar method
        varchar status
        timestamptz paid_at
    }
    AUDIT_LOG {
        bigint audit_id PK
        text entity_name
        bigint entity_id
        text operation
        timestamptz changed_at
        text changed_by
        jsonb old_data
        jsonb new_data
    }
```

`audit_log` хранит историю заказов и бронирований через пару `entity_name`, `entity_id`. Связь фиксируют триггеры. Внешнего ключа нет, поэтому история сохраняется после удаления записи.
