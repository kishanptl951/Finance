import pymysql
from app.core.config import settings

def upgrade():
    print(f"Connecting to database '{settings.DB_NAME}'...")
    conn = pymysql.connect(
        host=settings.DB_HOST,
        user=settings.DB_USER,
        password=settings.DB_PASSWORD,
        port=settings.DB_PORT,
        database=settings.DB_NAME
    )
    cursor = conn.cursor()
    try:
        # Check if guarantor_name column exists
        cursor.execute("SHOW COLUMNS FROM borrowers LIKE 'guarantor_name'")
        result = cursor.fetchone()
        if result is None:
            print("Adding guarantor columns...")
            cursor.execute("ALTER TABLE borrowers ADD COLUMN guarantor_name VARCHAR(255) DEFAULT NULL")
            cursor.execute("ALTER TABLE borrowers ADD COLUMN guarantor_phone VARCHAR(50) DEFAULT NULL")
            conn.commit()
            print("Successfully added guarantor columns to borrowers table.")
        else:
            print("Guarantor columns already exist.")
    except Exception as e:
        print(f"Error: {e}")
    finally:
        conn.close()

if __name__ == '__main__':
    upgrade()
