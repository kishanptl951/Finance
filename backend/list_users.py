import asyncio
import sys
sys.path.append('d:\\Finance\\backend')
from app.core.database import AsyncSessionLocal
from app.models.user import User
from sqlalchemy.future import select

async def main():
    async with AsyncSessionLocal() as db:
        result = await db.execute(select(User))
        users = result.scalars().all()
        if not users:
            print("No users found in the database.")
        else:
            for u in users:
                print(f"ID: {u.id}, Email: {u.email}, Active: {u.is_active}")

if __name__ == "__main__":
    asyncio.run(main())
