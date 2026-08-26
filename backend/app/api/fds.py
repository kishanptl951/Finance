from datetime import date, timedelta
from decimal import Decimal, ROUND_HALF_UP
from typing import List, Optional
from calendar import month_abbr
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from sqlalchemy import or_, and_, asc
from app.core.database import get_db
from app.api.deps import get_current_user
from app.models.user import User
from app.models.fd import FD
from app.schemas.fd import (
    FDCreate, FDUpdate, FDResponse,
    InterestScheduleResponse, InterestScheduleItem,
    FDRenewRequest
)

router = APIRouter(prefix="/fds", tags=["Fixed Deposits"])

# ── Comprehensive list of Indian banks ──
INDIAN_BANKS = [
    # Public Sector Banks
    "State Bank of India (SBI)",
    "Punjab National Bank (PNB)",
    "Bank of Baroda (BOB)",
    "Canara Bank",
    "Union Bank of India",
    "Bank of India (BOI)",
    "Indian Bank",
    "Central Bank of India",
    "Indian Overseas Bank (IOB)",
    "UCO Bank",
    "Bank of Maharashtra",
    "Punjab & Sind Bank",
    # Private Sector Banks
    "HDFC Bank",
    "ICICI Bank",
    "Axis Bank",
    "Kotak Mahindra Bank",
    "IndusInd Bank",
    "Yes Bank",
    "IDBI Bank",
    "Federal Bank",
    "South Indian Bank",
    "RBL Bank",
    "Bandhan Bank",
    "IDFC First Bank",
    "Karur Vysya Bank",
    "City Union Bank",
    "Tamilnad Mercantile Bank",
    "CSB Bank (Catholic Syrian Bank)",
    "DCB Bank",
    "Dhanlaxmi Bank",
    "Jammu & Kashmir Bank",
    "Karnataka Bank",
    "Lakshmi Vilas Bank",
    "Nainital Bank",
    # Small Finance Banks
    "AU Small Finance Bank",
    "Equitas Small Finance Bank",
    "Ujjivan Small Finance Bank",
    "Jana Small Finance Bank",
    "Suryoday Small Finance Bank",
    "Fincare Small Finance Bank",
    "ESAF Small Finance Bank",
    "North East Small Finance Bank",
    "Capital Small Finance Bank",
    "Utkarsh Small Finance Bank",
    "Shivalik Small Finance Bank",
    "Unity Small Finance Bank",
    # Payments Banks
    "Paytm Payments Bank",
    "Airtel Payments Bank",
    "India Post Payments Bank",
    "Fino Payments Bank",
    "Jio Payments Bank",
    # Regional Rural Banks (Major)
    "Aryavart Bank",
    "Baroda Gujarat Gramin Bank",
    "Baroda Rajasthan Kshetriya Gramin Bank",
    "Baroda UP Bank",
    "Chaitanya Godavari Grameena Bank",
    "Dakshin Bihar Gramin Bank",
    "Ellaquai Dehati Bank",
    "Jharkhand Rajya Gramin Bank",
    "Kerala Gramin Bank",
    "Madhya Pradesh Gramin Bank",
    "Maharashtra Gramin Bank",
    "Manipur Rural Bank",
    "Meghalaya Rural Bank",
    "Mizoram Rural Bank",
    "Nagaland Rural Bank",
    "Odisha Gramya Bank",
    "Paschim Banga Gramin Bank",
    "Prathama UP Gramin Bank",
    "Puduvai Bharathiar Grama Bank",
    "Punjab Gramin Bank",
    "Rajasthan Marudhara Gramin Bank",
    "Saptagiri Grameena Bank",
    "Sarva Haryana Gramin Bank",
    "Saurashtra Gramin Bank",
    "Tamil Nadu Grama Bank",
    "Telangana Grameena Bank",
    "Tripura Gramin Bank",
    "Uttarakhand Gramin Bank",
    "Uttarbanga Kshetriya Gramin Bank",
    "Vidharbha Konkan Gramin Bank",
    # Co-operative Banks (Major)
    "Saraswat Co-operative Bank",
    "Cosmos Co-operative Bank",
    "Shamrao Vithal Co-operative Bank",
    "Abhyudaya Co-operative Bank",
    "TJSB Sahakari Bank",
    "Bassein Catholic Co-operative Bank",
    # Foreign Banks (Operating in India)
    "Citibank India",
    "HSBC India",
    "Standard Chartered Bank India",
    "Deutsche Bank India",
    "Barclays Bank India",
    "DBS Bank India",
    "BNP Paribas India",
    # Post Office
    "India Post (Post Office)",
    # Other
    "Other",
]


def _calculate_monthly_interest(fd_amount: Decimal, interest_rate: Decimal) -> Decimal:
    """Calculate monthly interest: amount × rate / 100 / 12"""
    return (Decimal(str(fd_amount)) * Decimal(str(interest_rate)) / 100 / 12).quantize(
        Decimal("0.01"), rounding=ROUND_HALF_UP
    )


@router.get("/banks", response_model=List[str])
async def list_indian_banks(
    search: Optional[str] = None,
):
    """Return a list of Indian banks, optionally filtered by search query."""
    if search:
        query = search.lower()
        return [b for b in INDIAN_BANKS if query in b.lower()]
    return INDIAN_BANKS


@router.get("/", response_model=List[FDResponse])
async def list_fds(
    search: Optional[str] = None,
    status_filter: Optional[str] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Retrieve and list FDs, sorted by nearest maturity date first."""
    query = select(FD).filter(FD.user_id == current_user.id).order_by(asc(FD.maturity_date))
    
    conditions = []
    if search:
        search_pattern = f"%{search}%"
        conditions.append(or_(
            FD.client_name.like(search_pattern),
            FD.phone.like(search_pattern),
            FD.bank_name.like(search_pattern)
        ))
    if status_filter:
        conditions.append(FD.status == status_filter)
        
    if conditions:
        query = query.filter(and_(*conditions))
        
    result = await db.execute(query)
    return result.scalars().all()


@router.get("/summary")
async def get_fd_summary(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Return FD portfolio summary: total invested, year-end value, percentage gain, monthly yield."""
    today = date.today()
    year_end = date(today.year, 12, 31)

    result = await db.execute(
        select(FD).filter(FD.user_id == current_user.id)
    )
    all_fds = result.scalars().all()
    active_fds = [f for f in all_fds if f.status in ("Active", "Due Soon", "Renewed")]

    total_invested = Decimal("0")
    total_maturity_value = Decimal("0")
    total_monthly_yield = Decimal("0")
    total_year_end_value = Decimal("0")
    total_interest_this_year = Decimal("0")

    for f in active_fds:
        fd_amount = Decimal(str(f.fd_amount))
        rate = Decimal(str(f.interest_rate))
        monthly = (fd_amount * rate / 100 / 12).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)

        # Total tenure
        tenure_months = ((f.maturity_date.year - f.start_date.year) * 12
                         + (f.maturity_date.month - f.start_date.month))
        if tenure_months <= 0:
            tenure_months = 12

        total_interest = (monthly * tenure_months).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        maturity_amount = fd_amount + total_interest

        total_invested += fd_amount
        total_maturity_value += maturity_amount
        total_monthly_yield += monthly

        # Calculate how many months remain till year-end (or maturity, whichever comes first)
        effective_end = min(f.maturity_date, year_end)
        months_till_effective_end = max(0,
            (effective_end.year - today.year) * 12 + (effective_end.month - today.month)
        )

        # Interest earned from today to year-end (or maturity)
        interest_this_year = (monthly * months_till_effective_end).quantize(
            Decimal("0.01"), rounding=ROUND_HALF_UP
        )
        total_interest_this_year += interest_this_year
        total_year_end_value += fd_amount + interest_this_year

    # Percentage gain at year-end
    percentage_gain = Decimal("0")
    if total_invested > 0:
        percentage_gain = ((total_year_end_value - total_invested) / total_invested * 100).quantize(
            Decimal("0.01"), rounding=ROUND_HALF_UP
        )

    # Total FD count
    total_active = len(active_fds)
    total_all = len(all_fds)

    return {
        "total_active_fds": total_active,
        "total_fds": total_all,
        "total_invested": str(total_invested),
        "total_monthly_yield": str(total_monthly_yield),
        "total_yearly_yield": str((total_monthly_yield * 12).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)),
        "total_maturity_value": str(total_maturity_value),
        "total_year_end_value": str(total_year_end_value),
        "total_interest_this_year": str(total_interest_this_year),
        "percentage_gain_this_year": str(percentage_gain),
    }


@router.post("/", response_model=FDResponse, status_code=status.HTTP_201_CREATED)
async def create_fd(
    fd_in: FDCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Create a new Fixed Deposit entry with auto-calculated monthly interest."""
    # Validate: maturity_date must be after start_date
    if fd_in.maturity_date <= fd_in.start_date:
        raise HTTPException(
            status_code=422,
            detail="Maturity date must be after the start date."
        )

    # Auto-calculate monthly interest
    monthly_interest = _calculate_monthly_interest(fd_in.fd_amount, fd_in.interest_rate)

    new_fd = FD(
        user_id=current_user.id,
        client_name=fd_in.client_name,
        phone=fd_in.phone,
        bank_name=fd_in.bank_name,
        fd_amount=fd_in.fd_amount,
        interest_rate=fd_in.interest_rate,
        monthly_interest=monthly_interest,
        start_date=fd_in.start_date,
        maturity_date=fd_in.maturity_date,
        status=fd_in.status,
        notes=fd_in.notes
    )
    db.add(new_fd)
    await db.flush()

    # Re-query to load server-generated fields (created_at)
    result = await db.execute(select(FD).filter(FD.id == new_fd.id))
    return result.scalars().first()

@router.put("/{fd_id}", response_model=FDResponse)
async def update_fd(
    fd_id: int,
    fd_in: FDUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Edit Fixed Deposit details. Recalculates monthly interest if amount or rate changes."""
    result = await db.execute(
        select(FD).filter(FD.id == fd_id, FD.user_id == current_user.id)
    )
    fd = result.scalars().first()
    if not fd:
        raise HTTPException(status_code=404, detail="Fixed Deposit not found")
        
    update_data = fd_in.model_dump(exclude_unset=True)

    # Apply updates
    for field, value in update_data.items():
        setattr(fd, field, value)

    # Validate: maturity_date must be after start_date (check after applying updates)
    if fd.maturity_date <= fd.start_date:
        raise HTTPException(
            status_code=422,
            detail="Maturity date must be after the start date."
        )

    # Recalculate monthly interest if amount or rate was updated
    if "fd_amount" in update_data or "interest_rate" in update_data:
        fd.monthly_interest = _calculate_monthly_interest(fd.fd_amount, fd.interest_rate)
        
    return fd

@router.delete("/{fd_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_fd(
    fd_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Delete a Fixed Deposit."""
    result = await db.execute(
        select(FD).filter(FD.id == fd_id, FD.user_id == current_user.id)
    )
    fd = result.scalars().first()
    if not fd:
        raise HTTPException(status_code=404, detail="Fixed Deposit not found")
        
    await db.delete(fd)
    return None

@router.post("/{fd_id}/renew", response_model=FDResponse)
async def renew_fd(
    fd_id: int,
    renew_data: Optional[FDRenewRequest] = None,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Renew a Fixed Deposit.

    - Adds accrued interest to the FD principal amount
    - Optionally accepts a new interest rate and tenure
    - Auto-renews for the same tenure period if not specified
    - Sets status to 'Renewed'
    """
    result = await db.execute(
        select(FD).filter(FD.id == fd_id, FD.user_id == current_user.id)
    )
    fd = result.scalars().first()
    if not fd:
        raise HTTPException(status_code=404, detail="Fixed Deposit not found")
        
    # Calculate previous tenure in months
    prev_tenure_months = ((fd.maturity_date.year - fd.start_date.year) * 12
                          + (fd.maturity_date.month - fd.start_date.month))
    if prev_tenure_months <= 0:
        prev_tenure_months = 12  # Default to 1 year fallback

    # Calculate accrued interest for previous tenure
    monthly = _calculate_monthly_interest(fd.fd_amount, fd.interest_rate)
    accrued_interest = (monthly * prev_tenure_months).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)

    # Add interest to principal
    new_amount = (fd.fd_amount + accrued_interest).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    fd.fd_amount = new_amount

    # Apply optional overrides from the request
    new_tenure_months = prev_tenure_months
    if renew_data:
        if renew_data.new_interest_rate is not None:
            fd.interest_rate = renew_data.new_interest_rate
        if renew_data.new_tenure_months is not None:
            new_tenure_months = renew_data.new_tenure_months

    # Calculate tenure as days for accuracy
    tenure_days = int(new_tenure_months * 30.44)  # average days per month

    # Set new cycle
    today = date.today()
    fd.start_date = today
    fd.maturity_date = today + timedelta(days=tenure_days)
    fd.status = "Active"

    # Recalculate monthly interest with the (possibly new) rate and new amount
    fd.monthly_interest = _calculate_monthly_interest(fd.fd_amount, fd.interest_rate)
    
    return fd

@router.post("/{fd_id}/break", response_model=FDResponse)
async def break_fd(
    fd_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Break a Fixed Deposit early. Marks as 'Broken'."""
    result = await db.execute(
        select(FD).filter(FD.id == fd_id, FD.user_id == current_user.id)
    )
    fd = result.scalars().first()
    if not fd:
        raise HTTPException(status_code=404, detail="Fixed Deposit not found")
        
    fd.status = "Broken"
    return fd

@router.post("/{fd_id}/complete", response_model=FDResponse)
async def complete_fd(
    fd_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Mark a Fixed Deposit as completed/matured."""
    result = await db.execute(
        select(FD).filter(FD.id == fd_id, FD.user_id == current_user.id)
    )
    fd = result.scalars().first()
    if not fd:
        raise HTTPException(status_code=404, detail="Fixed Deposit not found")
        
    fd.status = "Completed"
    return fd

@router.get("/{fd_id}/interest-schedule", response_model=InterestScheduleResponse)
async def get_interest_schedule(
    fd_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Get month-by-month interest breakdown for an FD."""
    result = await db.execute(
        select(FD).filter(FD.id == fd_id, FD.user_id == current_user.id)
    )
    fd = result.scalars().first()
    if not fd:
        raise HTTPException(status_code=404, detail="Fixed Deposit not found")

    # Calculate tenure
    tenure_months = ((fd.maturity_date.year - fd.start_date.year) * 12
                     + (fd.maturity_date.month - fd.start_date.month))
    if tenure_months <= 0:
        tenure_months = 12

    monthly = _calculate_monthly_interest(fd.fd_amount, fd.interest_rate)
    total_interest = (monthly * tenure_months).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    maturity_amount = fd.fd_amount + total_interest

    # Build month-by-month schedule
    schedule = []
    cumulative = Decimal("0")
    current_date = fd.start_date

    for i in range(1, tenure_months + 1):
        # Advance month
        month_num = (current_date.month % 12) + 1
        year_num = current_date.year + (1 if current_date.month == 12 else 0)
        month_label = f"{month_abbr[month_num]} {year_num}"

        cumulative += monthly
        balance = fd.fd_amount + cumulative

        schedule.append(InterestScheduleItem(
            month=i,
            month_label=month_label,
            interest=monthly,
            cumulative_interest=cumulative.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP),
            balance=balance.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        ))

        # Move to next month
        current_date = date(year_num, month_num, 1)

    return InterestScheduleResponse(
        fd_id=fd.id,
        client_name=fd.client_name,
        fd_amount=fd.fd_amount,
        interest_rate=fd.interest_rate,
        monthly_interest=monthly,
        tenure_months=tenure_months,
        total_interest=total_interest,
        maturity_amount=maturity_amount,
        schedule=schedule
    )
