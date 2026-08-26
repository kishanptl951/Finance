import asyncio
from sqlalchemy import text
from app.core.database import engine

async def migrate_users():
    async with engine.begin() as conn:
        try:
            await conn.execute(text("ALTER TABLE users ADD COLUMN reset_otp VARCHAR(10);"))
            print("Added reset_otp column")
        except Exception as e:
            print(f"Error adding reset_otp: {e}")
            
        try:
            await conn.execute(text("ALTER TABLE users ADD COLUMN reset_otp_expires_at DATETIME;"))
            print("Added reset_otp_expires_at column")
        except Exception as e:
            print(f"Error adding reset_otp_expires_at: {e}")

if __name__ == "__main__":
    asyncio.run(migrate_users())
