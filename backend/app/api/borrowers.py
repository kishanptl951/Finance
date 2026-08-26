from datetime import date, timedelta
from decimal import Decimal, ROUND_HALF_UP
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, status, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from sqlalchemy import or_, and_
from sqlalchemy.orm import selectinload
from app.core.database import get_db
from app.api.deps import get_current_user
from app.models.user import User
from app.models.borrower import Borrower
from app.models.collection import BorrowerPayment
from app.schemas.borrower import BorrowerCreate, BorrowerUpdate, BorrowerResponse, PartialPaymentRequest
from app.schemas.collection import BorrowerPaymentResponse


def _next_due(from_date: date) -> date:
    """Calculate the next due date (~1 month from a given date)."""
    month = from_date.month % 12 + 1
    year = from_date.year + (1 if from_date.month == 12 else 0)
    day = min(from_date.day, 28)  # Safe day for all months
    return date(year, month, day)

router = APIRouter(prefix="/borrowers", tags=["Borrowers"])


def _calculate_monthly_interest(loan_amount: Decimal, interest_rate: Decimal) -> Decimal:
    """Calculate monthly interest: loan_amount × interest_rate / 100
    
    In Indian private lending, the interest rate is typically quoted as a monthly rate.
    e.g., ₹10,000 at 10% = ₹1,000 per month.
    """
    return (Decimal(str(loan_amount)) * Decimal(str(interest_rate)) / 100).quantize(
        Decimal("0.01"), rounding=ROUND_HALF_UP
    )


@router.get("/", response_model=List[BorrowerResponse])
async def list_borrowers(
    search: Optional[str] = None,
    status_filter: Optional[str] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Retrieve and filter borrowers for current admin user."""
    query = select(Borrower).filter(Borrower.user_id == current_user.id).options(
        selectinload(Borrower.payments)
    )
    
    conditions = []
    if search:
        search_pattern = f"%{search}%"
        conditions.append(or_(
            Borrower.name.like(search_pattern),
            Borrower.phone.like(search_pattern),
            Borrower.address.like(search_pattern)
        ))
    if status_filter:
        conditions.append(Borrower.status == status_filter)
        
    if conditions:
        query = query.filter(and_(*conditions))
        
    result = await db.execute(query)
    return result.scalars().all()

@router.post("/", response_model=BorrowerResponse, status_code=status.HTTP_201_CREATED)
async def create_borrower(
    borrower_in: BorrowerCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Add a new borrower with auto-calculated monthly interest."""
    # Auto-calculate monthly interest from loan_amount and interest_rate
    monthly_interest = _calculate_monthly_interest(borrower_in.loan_amount, borrower_in.interest_rate)

    new_borrower = Borrower(
        user_id=current_user.id,
        name=borrower_in.name,
        phone=borrower_in.phone,
        address=borrower_in.address,
        loan_amount=borrower_in.loan_amount,
        interest_rate=borrower_in.interest_rate,
        monthly_interest=monthly_interest,
        start_date=borrower_in.start_date,
        next_due_date=_next_due(borrower_in.start_date),
        expected_end_date=borrower_in.expected_end_date,
        notes=borrower_in.notes,
        status="Pending",
        renewal_count=0,
        total_interest_earned=Decimal("0"),
    )
    db.add(new_borrower)
    await db.flush()
    # Refresh to load relationships (empty payments) and server-generated fields
    result = await db.execute(
        select(Borrower).filter(Borrower.id == new_borrower.id).options(selectinload(Borrower.payments))
    )
    return result.scalars().first()

@router.put("/{borrower_id}", response_model=BorrowerResponse)
async def update_borrower(
    borrower_id: int,
    borrower_in: BorrowerUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Edit borrower details. Recalculates monthly interest if loan amount or rate changes."""
    result = await db.execute(
        select(Borrower)
        .filter(Borrower.id == borrower_id, Borrower.user_id == current_user.id)
        .options(selectinload(Borrower.payments))
    )
    borrower = result.scalars().first()
    if not borrower:
        raise HTTPException(status_code=404, detail="Borrower not found")
        
    # Update fields
    update_data = borrower_in.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        if field != "monthly_interest":  # Don't let manual monthly_interest override
            setattr(borrower, field, value)

    # Recalculate monthly interest if loan amount or rate was updated
    if "loan_amount" in update_data or "interest_rate" in update_data:
        borrower.monthly_interest = _calculate_monthly_interest(
            borrower.loan_amount, borrower.interest_rate
        )
        
    return borrower

@router.delete("/{borrower_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_borrower(
    borrower_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Delete a borrower."""
    result = await db.execute(
        select(Borrower).filter(Borrower.id == borrower_id, Borrower.user_id == current_user.id)
    )
    borrower = result.scalars().first()
    if not borrower:
        raise HTTPException(status_code=404, detail="Borrower not found")
        
    await db.delete(borrower)
    return None

@router.post("/{borrower_id}/pay", response_model=BorrowerResponse)
async def complete_loan(
    borrower_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Complete a loan — borrower pays full principal + final month interest.
    
    Records a full_settlement payment and sets status to Completed.
    Returns the updated borrower with total_interest_earned for the celebration popup.
    """
    result = await db.execute(
        select(Borrower)
        .filter(Borrower.id == borrower_id, Borrower.user_id == current_user.id)
        .options(selectinload(Borrower.payments))
    )
    borrower = result.scalars().first()
    if not borrower:
        raise HTTPException(status_code=404, detail="Borrower not found")
        
    if borrower.status == "Completed":
        raise HTTPException(status_code=400, detail="Loan already completed")
    
    # Final interest payment amount
    final_interest = borrower.monthly_interest
    
    # Full settlement amount = principal + final interest
    settlement_amount = borrower.loan_amount + final_interest
        
    # Create full settlement payment entry
    payment = BorrowerPayment(
        borrower_id=borrower.id,
        payment_amount=settlement_amount,
        payment_date=date.today(),
        payment_type="full_settlement",
        status="Done"
    )
    db.add(payment)
    
    # Update borrower — add final interest to cumulative total
    borrower.total_interest_earned = Decimal(str(borrower.total_interest_earned or 0)) + final_interest
    borrower.status = "Completed"
    
    await db.flush()
    
    # Re-fetch to get updated relationships
    result = await db.execute(
        select(Borrower)
        .filter(Borrower.id == borrower_id)
        .options(selectinload(Borrower.payments))
    )
    return result.scalars().first()

@router.post("/{borrower_id}/renew", response_model=BorrowerResponse)
async def renew_loan(
    borrower_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Renew a loan — borrower pays interest only, loan continues for next month.
    
    Records an interest_only payment, increments renewal_count,
    adds interest to total_interest_earned, and keeps status as Pending.
    """
    result = await db.execute(
        select(Borrower)
        .filter(Borrower.id == borrower_id, Borrower.user_id == current_user.id)
        .options(selectinload(Borrower.payments))
    )
    borrower = result.scalars().first()
    if not borrower:
        raise HTTPException(status_code=404, detail="Borrower not found")
        
    if borrower.status == "Completed":
        raise HTTPException(status_code=400, detail="Loan already completed — cannot renew")
    
    interest_amount = borrower.monthly_interest
    
    # Create interest-only payment entry
    payment = BorrowerPayment(
        borrower_id=borrower.id,
        payment_amount=interest_amount,
        payment_date=date.today(),
        payment_type="interest_only",
        status="Done"
    )
    db.add(payment)
    
    # Update borrower tracking
    borrower.renewal_count = (borrower.renewal_count or 0) + 1
    borrower.total_interest_earned = Decimal(str(borrower.total_interest_earned or 0)) + interest_amount
    # Advance next due date by 1 month
    borrower.next_due_date = _next_due(borrower.next_due_date or date.today())
    # Status stays Pending — loan continues for next month
    borrower.status = "Pending"
    
    await db.flush()
    
    # Re-fetch to get updated relationships
    result = await db.execute(
        select(Borrower)
        .filter(Borrower.id == borrower_id)
        .options(selectinload(Borrower.payments))
    )
    return result.scalars().first()

@router.post("/{borrower_id}/partial-pay", response_model=BorrowerResponse)
async def partial_pay_loan(
    borrower_id: int,
    payment_in: PartialPaymentRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Make a partial payment (interest + partial principal return)."""
    result = await db.execute(
        select(Borrower)
        .filter(Borrower.id == borrower_id, Borrower.user_id == current_user.id)
        .options(selectinload(Borrower.payments))
    )
    borrower = result.scalars().first()
    if not borrower:
        raise HTTPException(status_code=404, detail="Borrower not found")
        
    if borrower.status == "Completed":
        raise HTTPException(status_code=400, detail="Loan already completed")
    
    if payment_in.interest_amount > 0:
        payment_int = BorrowerPayment(
            borrower_id=borrower.id,
            payment_amount=payment_in.interest_amount,
            payment_date=date.today(),
            payment_type="interest_only",
            status="Done"
        )
        db.add(payment_int)
        borrower.total_interest_earned = Decimal(str(borrower.total_interest_earned or 0)) + payment_in.interest_amount
        borrower.renewal_count = (borrower.renewal_count or 0) + 1

    if payment_in.principal_amount > 0:
        payment_prin = BorrowerPayment(
            borrower_id=borrower.id,
            payment_amount=payment_in.principal_amount,
            payment_date=date.today(),
            payment_type="principal_return",
            status="Done"
        )
        db.add(payment_prin)
        borrower.loan_amount = Decimal(str(borrower.loan_amount)) - payment_in.principal_amount
        
        if borrower.loan_amount <= 0:
            borrower.status = "Completed"
            borrower.loan_amount = Decimal("0")
            borrower.monthly_interest = Decimal("0")
        else:
            borrower.monthly_interest = _calculate_monthly_interest(borrower.loan_amount, borrower.interest_rate)

    await db.flush()
    
    result = await db.execute(
        select(Borrower)
        .filter(Borrower.id == borrower_id)
        .options(selectinload(Borrower.payments))
    )
    return result.scalars().first()
