import asyncio
from app.core.database import AsyncSessionLocal
from app.models.user import User
from sqlalchemy import delete

async def clear_users():
    async with AsyncSessionLocal() as db:
        try:
            await db.execute(delete(User))
            await db.commit()
            print("Successfully deleted all users.")
        except Exception as e:
            await db.rollback()
            print(f"Error: {e}")

if __name__ == "__main__":
    asyncio.run(clear_users())

