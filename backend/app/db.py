import os
from contextlib import contextmanager

import psycopg
from psycopg.rows import dict_row


@contextmanager
def get_connection():
    if "DATABASE_URL" in os.environ:
        connection = psycopg.connect(os.environ["DATABASE_URL"], row_factory=dict_row)
    else:
        connection = psycopg.connect(
            host=os.environ["DB_HOST"],
            dbname=os.environ["POSTGRES_DB"],
            user=os.environ["APP_DB_USER"],
            password=os.environ["APP_DB_PASSWORD"],
            row_factory=dict_row,
        )
    with connection:
        with connection.cursor() as cursor:
            cursor.execute("SET search_path TO restaurant, public")
        yield connection
