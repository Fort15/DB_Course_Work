# Материалы к сдаче

| Материал | Где находится |
| --- | --- |
| Код FastAPI и контракт OpenAPI | [backend/app](../backend/app), Swagger `/docs`, схема `/openapi.json` |
| Предметная область и модель | [Модель данных](02-data-model.md), ER-диаграмма ниже |
| SQL и наполнение | [Миграции](../database/migrations), [демоданные](../database/seed/010_demo_data.sql), [пакетный импорт](../database/import) |
| Проверки | [API-тесты](../backend/tests/test_api.py), [SQL-проверки](../database/tests) |
| Аналитика и производительность | [SQL-запросы](../database/queries/analytics.sql), [генератор](../database/performance), [план замеров](03-performance.md) |
| Развёртывание и защита | [README](../README.md), [сценарии Swagger](04-demo.md) |

Команда перед сдачей сверяет ER-диаграмму с итоговой схемой, добавляет фактические замеры производительности и описания вклада остальных участников.

## ER-диаграмма

Схема показывает связи по внешним ключам после миграций `001`–`004`. Связи клиента и брони с заказом допускают пустое значение. PostgreSQL хранит аудит отдельно, в `audit_log`.

```mermaid
erDiagram
    RESTAURANTS ||--o{ DINING_TABLES : содержит
    RESTAURANTS ||--o{ EMPLOYEES : нанимает
    RESTAURANTS ||--o{ RESTAURANT_MENU_ITEMS : предлагает
    MENU_CATEGORIES ||--o{ MENU_ITEMS : объединяет
    MENU_ITEMS ||--o{ RESTAURANT_MENU_ITEMS : представлено
    DINING_TABLES ||--o{ RESERVATIONS : бронируется
    CUSTOMERS o|--o{ RESERVATIONS : бронирует
    DINING_TABLES ||--o{ ORDERS : обслуживает
    EMPLOYEES ||--o{ ORDERS : оформляет
    CUSTOMERS o|--o{ ORDERS : размещает
    RESERVATIONS o|--o{ ORDERS : связывает
    ORDERS ||--o{ ORDER_ITEMS : включает
    MENU_ITEMS ||--o{ ORDER_ITEMS : указано
    RESTAURANT_MENU_ITEMS ||--o{ ORDER_ITEMS : задаёт_цену
    ORDERS ||--o{ PAYMENTS : оплачивается
```

## Вклад Саши

- §7. Доработал FastAPI и Swagger, операции с меню филиала, поиск сотрудников, фильтрацию и сортировку, обработку ошибок PostgreSQL, вызов составной операции заказа и отчёты.
- §8. Добавил интеграционные HTTP-тесты с PostgreSQL и воспроизводимый запуск приложения и тестов через Docker Compose.
- §9–§10. Обновил README, собрал материалы в репозитории и подготовил последовательность демонстрации API к защите.
