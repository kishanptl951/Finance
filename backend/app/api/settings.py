import json
from typing import Dict, Any
from fastapi import APIRouter, Depends, HTTPException, UploadFile, File, status
from fastapi.responses import StreamingResponse
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from sqlalchemy import delete
import io
from app.core.database import get_db
from app.api.deps import get_current_user
from app.models.user import User
from app.models.borrower import Borrower
from app.models.collection import BorrowerPayment
from app.models.fd import FD
from app.models.notification import Notification

router = APIRouter(prefix="/settings", tags=["Settings & Database Operations"])

@router.get("/backup")
async def backup_database(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Generate a full JSON backup of the user's data (borrowers, payments, FDs, notifications)."""
    # 1. Fetch Borrowers
    result_b = await db.execute(select(Borrower).filter(Borrower.user_id == current_user.id))
    borrowers = result_b.scalars().all()
    
    borrower_data = []
    borrower_ids = []
    for b in borrowers:
        borrower_ids.append(b.id)
        borrower_data.append({
            "id": b.id,
            "name": b.name,
            "phone": b.phone,
            "address": b.address,
            "loan_amount": float(b.loan_amount),
            "monthly_interest": float(b.monthly_interest),
            "interest_rate": float(b.interest_rate) if b.interest_rate else 0.0,
            "start_date": b.start_date.isoformat() if b.start_date else None,
            "notes": b.notes,
            "status": b.status,
            "created_at": b.created_at.isoformat() if b.created_at else None
        })

    # 2. Fetch Borrower Payments (linked to user's borrowers)
    payment_data = []
    if borrower_ids:
        result_p = await db.execute(
            select(BorrowerPayment).filter(BorrowerPayment.borrower_id.in_(borrower_ids))
        )
        payments = result_p.scalars().all()
        for p in payments:
            payment_data.append({
                "id": p.id,
                "borrower_id": p.borrower_id,
                "payment_amount": float(p.payment_amount),
                "payment_date": p.payment_date.isoformat(),
                "status": p.status
            })

    # 3. Fetch FDs
    result_fd = await db.execute(select(FD).filter(FD.user_id == current_user.id))
    fds = result_fd.scalars().all()
    fd_data = []
    for f in fds:
        fd_data.append({
            "id": f.id,
            "client_name": f.client_name,
            "phone": f.phone,
            "bank_name": f.bank_name,
            "fd_amount": float(f.fd_amount),
            "interest_rate": float(f.interest_rate),
            "start_date": f.start_date.isoformat(),
            "maturity_date": f.maturity_date.isoformat(),
            "status": f.status,
            "notes": f.notes,
            "created_at": f.created_at.isoformat() if f.created_at else None
        })

    # Assemble payload
    backup_payload = {
        "version": "1.0",
        "user_email": current_user.email,
        "borrowers": borrower_data,
        "payments": payment_data,
        "fds": fd_data
    }
    
    # Return as JSON file download
    json_str = json.dumps(backup_payload, indent=2)
    stream = io.BytesIO(json_str.encode("utf-8"))
    
    return StreamingResponse(
        stream,
        media_type="application/json",
        headers={"Content-Disposition": f"attachment; filename=finance_backup_{current_user.id}.json"}
    )

@router.post("/restore")
async def restore_database(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Restore database from a previously generated JSON backup file."""
    try:
        content = await file.read()
        data = json.loads(content.decode("utf-8"))
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid JSON file format")

    if "version" not in data or "borrowers" not in data or "fds" not in data:
        raise HTTPException(status_code=400, detail="Invalid backup file structure")

    # 1. Clear existing data for this user
    # Delete FDs
    await db.execute(delete(FD).filter(FD.user_id == current_user.id))
    
    # Delete Payments and Borrowers
    result_b = await db.execute(select(Borrower.id).filter(Borrower.user_id == current_user.id))
    borrower_ids = result_b.scalars().all()
    if borrower_ids:
        await db.execute(delete(BorrowerPayment).filter(BorrowerPayment.borrower_id.in_(borrower_ids)))
        await db.execute(delete(Borrower).filter(Borrower.user_id == current_user.id))
        
    await db.flush()

    # Map old borrower ID to new database borrower ID to preserve payments relation
    borrower_id_mapping = {}

    # 2. Restore Borrowers
    for b_dict in data.get("borrowers", []):
        old_id = b_dict.get("id")
        new_b = Borrower(
            user_id=current_user.id,
            name=b_dict.get("name"),
            phone=b_dict.get("phone"),
            address=b_dict.get("address"),
            loan_amount=b_dict.get("loan_amount"),
            interest_rate=b_dict.get("interest_rate", 0),
            monthly_interest=b_dict.get("monthly_interest"),
            start_date=b_dict.get("start_date"),
            notes=b_dict.get("notes"),
            status=b_dict.get("status", "Pending")
        )
        db.add(new_b)
        await db.flush() # Generate new ID
        borrower_id_mapping[old_id] = new_b.id

    # 3. Restore Payments
    for p_dict in data.get("payments", []):
        old_b_id = p_dict.get("borrower_id")
        new_b_id = borrower_id_mapping.get(old_b_id)
        if new_b_id:
            new_p = BorrowerPayment(
                borrower_id=new_b_id,
                payment_amount=p_dict.get("payment_amount"),
                payment_date=p_dict.get("payment_date"),
                status=p_dict.get("status", "Done")
            )
            db.add(new_p)

    # 4. Restore FDs
    for f_dict in data.get("fds", []):
        new_fd = FD(
            user_id=current_user.id,
            client_name=f_dict.get("client_name"),
            phone=f_dict.get("phone"),
            bank_name=f_dict.get("bank_name"),
            fd_amount=f_dict.get("fd_amount"),
            interest_rate=f_dict.get("interest_rate"),
            start_date=f_dict.get("start_date"),
            maturity_date=f_dict.get("maturity_date"),
            status=f_dict.get("status", "Active"),
            notes=f_dict.get("notes")
        )
        db.add(new_fd)

    await db.commit()
    return {"status": "success", "message": "Database restored successfully"}
