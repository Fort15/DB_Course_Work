# Курсовой проект по базам данных — сеть ресторанов

Это рабочая основа командного курсового проекта. Решения в `docs/` приняты как начальная версия и могут уточняться после обсуждения с преподавателем.

## Идея

Система управляет несколькими филиалами ресторана: столиками, бронированиями, заказами в зале, меню филиалов и оплатами. Центральный бизнес-риск, который демонстрирует проект, — недопущение двойного бронирования одного столика на пересекающиеся интервалы.

## Запуск

```bash
cp .env.example .env
docker compose up --build
```

После первого запуска:

- API: http://localhost:8000;
- Swagger: http://localhost:8000/docs;
- PostgreSQL: `localhost:5432`.

Чтобы начать с чистой базы после изменения миграций:

```bash
docker compose down -v
docker compose up --build
```

Проверки БД:

```bash
docker compose exec -T db psql -U postgres -d restaurant_course -f /workspace/database/tests/course_checks.sql
```

Нагрузочный набор создаётся одной командой; по умолчанию добавляется 120 000 заказов и не менее 360 000 их позиций:

```bash
docker compose exec -T db psql -U postgres -d restaurant_course -v p_order_count=120000 -f /workspace/database/performance/generate_performance_data.sql
```

`postgres` применяется только для создания схемы и тестовых данных. API подключается отдельной ролью `restaurant_app` без прав администратора; её имя и пароль задаются только в локальном `.env`, который исключён из Git.

## Быстрый старт для команды

1. Прочитать [план работ](docs/01-plan.md).
2. Утвердить спорные решения из [модели данных](docs/02-data-model.md).
3. Нарисовать обновлённую ER-диаграмму по этой модели.
4. Создать репозиторий и реализовать первую миграцию.

## Предварительный стек

- PostgreSQL 16+;
- Python 3.12 + FastAPI;
- SQLAlchemy + Alembic;
- pytest;
- Docker Compose.

## Целевой состав

```text
database/       SQL, миграции, генераторы и тесты БД
backend/        API-приложение
docs/           проектные решения, ER-диаграмма, результаты замеров
tests/          интеграционные/API-тесты
docker-compose.yml
README.md
```

Подробности — в `docs/`.
