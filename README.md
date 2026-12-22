# Информационная система ресторана

Курсовой проект по базам данных. Система предназначена для работы сети ресторанов: учёта филиалов, сотрудников, столиков, клиентов, меню, бронирований, заказов и платежей. Управляющий может получать отчёты о продажах, выручке и работе сотрудников.

**Стек:** PostgreSQL 16, Python 3.12, FastAPI, psycopg, Docker Compose.

## Структура проекта

- `database/migrations/` — схема, ограничения, серверные функции, представления и индексы.
- `database/seed/` — первоначальное наполнение.
- `database/import/` — пакетная загрузка клиентов из CSV с проверкой данных.
- `database/performance/` — генерация нагрузочных данных и исследование индексов.
- `database/tests/` — SQL-сценарии тестирования.
- `backend/` — REST API и автоматизированные тесты.
- `docs/` — ER-диаграмма и её исходное описание.

## ER-диаграмма

![ER-диаграмма](docs/er_diagram.png)

Редактируемое описание схемы: [schema.dbml](docs/schema.dbml).

В схеме `restaurant` 12 таблиц. Основные функциональные зависимости:

| Определяющие атрибуты | Зависимые атрибуты |
|---|---|
| `restaurant_id` | Название, адрес, телефон филиала и его активность |
| `employee_id` | ФИО, табельный номер, должность и филиал |
| `(restaurant_id, table_number)` | Идентификатор столика, вместимость, активность |
| `customer_id` (или уникальный телефон) | Данные клиента |
| `(category_id, name)` в menu_items | Идентификатор блюда и его атрибуты |
| `(restaurant_id, menu_item_id)` | Идентификатор предложения, цена и доступность блюда в филиале |
| `order_id` (или уникальный номер заказа) | Столик, сотрудник, клиент, бронь, время и статус заказа |
| `(order_id, line_number)` | Предложение меню, количество и цена позиции |
| `reservation_id` | Столик, клиент, интервал, число гостей и статус |
| `payment_id` | Заказ, сумма, способ, время и статус платежа |

Каталог блюд отделён от предложений филиалов, поскольку цена и доступность могут различаться между ресторанами. Позиция заказа хранит ссылку на предложение и цену на момент добавления блюда. Идентификатор блюда определяется через предложение, поэтому повторная ссылка в order_items удалена. Столик определяется уникальной парой «филиал, номер». Журнал аудита хранит идентификатор изменённой сущности и JSON-снимки без внешнего ключа, чтобы сохранять историю удалённых записей.

Ограничения и триггеры проверяют вместимость столика, совпадение филиалов сотрудника и столика, доступность блюда и сумму платежей. Пересечение активных бронирований одного столика запрещено исключающим ограничением. RESTRICT защищает связанные операционные данные от удаления, CASCADE удаляет зависимые позиции заказа, SET NULL сохраняет историю заказа при удалении клиента или брони. Изменение идентификаторов не предусмотрено, поэтому для внешних ключей используется стандартное действие ON UPDATE NO ACTION.

## Запуск

Необходим Docker Desktop или Docker Engine с Docker Compose.

```bash
git clone https://github.com/Fort15/DB_Course_Work.git
cd DB_Course_Work
cp .env.example .env
```

В файле `.env` задайте значения `POSTGRES_PASSWORD` и `APP_DB_PASSWORD`. Пароли не добавляются в Git.

```bash
docker compose up -d --build
docker compose ps
```

При первом запуске автоматически применяются миграции, загружаются демонстрационные данные и создаётся отдельная роль для API.

- Swagger UI — [http://localhost:8000/docs](http://localhost:8000/docs).
- Проверка API — [http://localhost:8000/health](http://localhost:8000/health).
- PostgreSQL — `localhost:15432`, база `restaurant_course`. Логин и пароль задаются в `.env`.
- Порты можно изменить через `DB_PORT` и `API_PORT`.

## Демонстрация

Через Swagger UI доступны следующие сценарии:

1. Управление филиалами, клиентами, столиками и предложениями меню.
2. Бронирование столика через `POST /reservations`, просмотр и отмена брони.
3. Создание заказа с первой позицией через `POST /orders/with-item`, добавление блюд через `POST /orders/{order_id}/items` и оплата через `POST /orders/{order_id}/complete`.
4. Отчёты о выручке, популярных блюдах, платежах и бронированиях через `GET /reports/...`.

Аналитические отчёты доступны и в PostgreSQL:

```sql
SELECT * FROM restaurant.vw_monthly_categories;
SELECT * FROM restaurant.vw_dish_ranking;
SELECT * FROM restaurant.vw_employee_checks;
```

Обновление материализованного представления дневных показателей:

```sql
REFRESH MATERIALIZED VIEW restaurant.mv_daily_restaurant_metrics;
```

## Импорт и исследование производительности

Пакетный импорт клиентов:

```bash
docker compose exec -T db sh -lc 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /workspace/database/import/batch_import_customers.sql'
```

Генерация 120 000 нагрузочных записей (20 000 заказов, 20 000 клиентов, 60 000 позиций и 20 000 платежей):

```bash
docker compose exec -T db sh -lc 'psql -v ON_ERROR_STOP=1 -v p_order_count=20000 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /workspace/database/performance/generate_performance_data.sql'
```

Сравнение планов запросов до и после создания индексов:

```bash
docker compose exec -T db sh -lc 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /workspace/database/performance/compare_indexes.sql'
```

[Результаты исследования](database/performance/performance_results.md).

## Тестирование

```bash
docker compose --profile test run --rm api-tests
```

Конкурентное бронирование проверяется в двух сессиях PostgreSQL последовательным запуском файлов `database/tests/concurrency_session_1.sql` и `database/tests/concurrency_session_2.sql` во время паузы первой сессии.

Остановка приложения с сохранением данных:

```bash
docker compose down
```
