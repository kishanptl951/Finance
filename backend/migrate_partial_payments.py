import asyncio
import pymysql
from app.core.config import settings

def migrate_database():
    """Add pending_balance column to borrowers for partial payments."""
    print(f"Connecting to database '{settings.DB_NAME}'...")
    connection = pymysql.connect(
        host=settings.DB_HOST,
        user=settings.DB_USER,
        password=settings.DB_PASSWORD,
        port=settings.DB_PORT,
        database=settings.DB_NAME
    )
    try:
        with connection.cursor() as cursor:
            # 1. Add pending_balance to borrowers
            print("Adding pending_balance to borrowers...")
            try:
                cursor.execute("ALTER TABLE borrowers ADD COLUMN pending_balance DECIMAL(15,2) DEFAULT 0.00 AFTER monthly_interest")
                print("Successfully added pending_balance.")
            except pymysql.err.OperationalError as e:
                if e.args[0] == 1060: # Duplicate column name
                    print("pending_balance column already exists.")
                else:
                    raise e
                    
            # 2. Add description to borrower_payments
            print("Adding description to borrower_payments...")
            try:
                cursor.execute("ALTER TABLE borrower_payments ADD COLUMN description TEXT DEFAULT NULL AFTER status")
                print("Successfully added description.")
            except pymysql.err.OperationalError as e:
                if e.args[0] == 1060:
                    print("description column already exists.")
                else:
                    raise e
                    
        connection.commit()
        print("Migration complete!")
    finally:
        connection.close()

if __name__ == "__main__":
    migrate_database()
