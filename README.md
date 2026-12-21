# Курсовой проект по базам данных — сеть ресторанов

PostgreSQL хранит данные филиалов, столиков, клиентов, меню, бронирований, заказов и оплат. FastAPI даёт доступ к операциям через Swagger. База проверяет пересечения броней и выполняет составные операции заказа атомарно.

## Запуск

Понадобится Docker Desktop или Docker Engine с Compose v2. В корне проекта скопируйте настройки:

```powershell
Copy-Item .env.example .env
```

В Bash используйте `cp .env.example .env`. В локальном `.env` задайте разные пароли администратора PostgreSQL и роли приложения. Этот файл исключён из Git.

```sh
docker compose up --build -d --wait
```

- [Swagger](http://127.0.0.1:8000/docs), [OpenAPI](http://127.0.0.1:8000/openapi.json), [проверка API и БД](http://127.0.0.1:8000/health).
- PostgreSQL доступен на `127.0.0.1:15432`. При конфликте портов задайте `API_PORT` и `DB_PORT` в `.env`.
- При создании нового тома PostgreSQL выполняет миграции `001`–`006`, загружает `010_demo_data.sql` и создаёт прикладную роль с явными правами на используемые операции.
- `docker compose down` останавливает проект и сохраняет том. Скрипты первичной инициализации выполняются только для пустого тома. Для проверки новых миграций или прав используйте новый проект Compose с отдельными портами.

## Проверки

Интеграционные тесты обращаются по HTTP к работающему FastAPI и использующемуся им PostgreSQL. Они создают тестовые записи, поэтому запускайте их в отдельной базе. В PowerShell задайте `$env:API_PORT = '18000'` и `$env:DB_PORT = '25432'`. В Bash используйте `export API_PORT=18000 DB_PORT=25432`.

```sh
docker compose -p restaurant-api-check run --rm --build api-tests
docker compose -p restaurant-api-check exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /workspace/database/tests/course_checks.sql'
docker compose -p restaurant-api-check exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /workspace/database/tests/dima_checks.sql'
docker compose -p restaurant-api-check exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /workspace/database/tests/report_checks.sql'
docker compose -p restaurant-api-check down
```

Тесты проверяют Swagger, CRUD, валидацию, две параллельные попытки брони, откаты операций с заказом и контрольные результаты трёх отчётов. Для повторной инициализации под новым именем поменяйте `-p`. Команда `down -v` удаляет данные тома выбранного проекта.

Для отдельного эксперимента с производительностью используйте нагрузочный генератор. Пример добавляет 120 000 заказов и не менее 360 000 позиций:

```sh
docker compose exec -T db sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v p_order_count=120000 -f /workspace/database/performance/generate_performance_data.sql'
```

## Демонстрация и материалы

- [Сценарии Swagger и блок Саши к защите](docs/04-demo.md)
- [Предметная область и модель данных](docs/02-data-model.md), [ER-диаграмма](docs/05-submission.md#er-диаграмма)
- [Перечень материалов и вклад участников](docs/05-submission.md)
- [Пакетный импорт](database/import/batch_import_customers.sql), [SQL-аналитика](database/queries/analytics.sql), [план замеров](docs/03-performance.md)
