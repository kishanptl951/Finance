import asyncio
import pymysql
from sqlalchemy.ext.asyncio import create_async_engine
from app.core.config import settings
from app.models import Base

def create_database_if_not_exists():
    """Sync operation to create MySQL database if it does not exist."""
    print(f"Checking if database '{settings.DB_NAME}' exists...")
    connection = pymysql.connect(
        host=settings.DB_HOST,
        user=settings.DB_USER,
        password=settings.DB_PASSWORD,
        port=settings.DB_PORT
    )
    try:
        with connection.cursor() as cursor:
            cursor.execute(f"CREATE DATABASE IF NOT EXISTS {settings.DB_NAME}")
        connection.commit()
        print(f"Database '{settings.DB_NAME}' verified/created.")
    finally:
        connection.close()

async def init_tables():
    """Async operation to create tables using SQLAlchemy metadata."""
    print("Initializing tables in database...")
    engine = create_async_engine(settings.async_database_url, echo=True)
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    await engine.dispose()
    print("Tables initialized successfully!")

def main():
    try:
        create_database_if_not_exists()
        asyncio.run(init_tables())
    except Exception as e:
        print(f"Error initializing database: {e}")

if __name__ == "__main__":
    main()
