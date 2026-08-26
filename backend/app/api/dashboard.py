from datetime import date, timedelta
from typing import List
from decimal import Decimal, ROUND_HALF_UP
from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from sqlalchemy import func, extract
from sqlalchemy.orm import selectinload
from app.core.database import get_db
from app.api.deps import get_current_user
from app.models.user import User
from app.models.borrower import Borrower
from app.models.collection import BorrowerPayment
from app.models.fd import FD
from app.schemas.dashboard import (
    DashboardResponse, LoanSummary, FDSummary,
    DashboardAlerts, AlertItem, ChartDataPoint, IncomeDistribution,
    LoanStatusBreakdown, RecentActivityItem, MoneyFlowSummary
)

router = APIRouter(prefix="/dashboard", tags=["Dashboard"])

@router.get("/", response_model=DashboardResponse)
async def get_dashboard(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Calculate and return aggregated business statistics for the agent dashboard."""
    today = date.today()
    current_year = today.year
    current_month = today.month

    # ─── 1. Load all borrowers with payments ───
    result_b = await db.execute(
        select(Borrower)
        .filter(Borrower.user_id == current_user.id)
        .options(selectinload(Borrower.payments))
    )
    borrowers = result_b.scalars().all()

    # ─── 2. Compute Loan Summary Metrics ───
    total_borrowers = len(borrowers)
    active_borrowers = sum(1 for b in borrowers if b.status == "Pending")
    completed_borrowers = sum(1 for b in borrowers if b.status == "Completed")

    # Total money ever lent (all borrowers — active + completed)
    total_money_lent = sum(Decimal(str(b.loan_amount)) for b in borrowers)

    # Currently outstanding principal (active loans only)
    active_money_lent = sum(Decimal(str(b.loan_amount)) for b in borrowers if b.status == "Pending")

    # Total interest earned so far (from all borrowers)
    total_interest_earned = sum(Decimal(str(b.total_interest_earned or 0)) for b in borrowers)

    # Expected monthly interest from active loans
    expected_monthly_interest = sum(
        Decimal(str(b.monthly_interest)) for b in borrowers if b.status == "Pending"
    )

    # Expected total interest from active loans (rough estimate: monthly × 12 if no end date)
    expected_total_interest = Decimal("0")
    for b in borrowers:
        if b.status == "Pending":
            # If there's an expected end date, calculate months remaining
            if b.expected_end_date:
                months_remaining = ((b.expected_end_date.year - today.year) * 12
                                    + (b.expected_end_date.month - today.month))
                if months_remaining <= 0:
                    months_remaining = 1
                expected_total_interest += Decimal(str(b.monthly_interest)) * months_remaining
            else:
                # Default: estimate 12 months
                expected_total_interest += Decimal(str(b.monthly_interest)) * 12

    # Expected total collection = active principal + expected interest from active loans
    expected_total_collection = active_money_lent + expected_total_interest

    # Principal collected back (from completed loans)
    principal_collected_back = sum(
        Decimal(str(b.loan_amount)) for b in borrowers if b.status == "Completed"
    )

    # This month interest (actual payments this month)
    this_month_interest = Decimal("0")
    this_year_interest = Decimal("0")
    for b in borrowers:
        for p in b.payments:
            if p.payment_date.year == current_year and p.payment_date.month == current_month:
                this_month_interest += Decimal(str(p.payment_amount))
            if p.payment_date.year == current_year:
                this_year_interest += Decimal(str(p.payment_amount))

    # Pending collections (monthly interest from active borrowers who haven't paid yet this month)
    # If they paid, their next_due_date would have been pushed to next month or later.
    pending_collections = Decimal("0")
    for b in borrowers:
        if b.status == "Pending" and b.next_due_date:
            # If the due date is in the past, or in the current month
            if b.next_due_date < today or (b.next_due_date.year == current_year and b.next_due_date.month == current_month):
                pending_collections += Decimal(str(b.monthly_interest))

    loan_summary = LoanSummary(
        total_borrowers=total_borrowers,
        active_borrowers=active_borrowers,
        completed_borrowers=completed_borrowers,
        total_money_lent=total_money_lent,
        active_money_lent=active_money_lent,
        total_interest_earned=total_interest_earned,
        expected_monthly_interest=expected_monthly_interest,
        expected_total_interest=expected_total_interest,
        expected_total_collection=expected_total_collection,
        principal_collected_back=principal_collected_back,
        this_month_interest=this_month_interest,
        this_year_interest=this_year_interest,
        pending_collections=pending_collections,
    )

    # ─── 3. FD Summary Metrics ───
    result_fd_all = await db.execute(
        select(FD).filter(FD.user_id == current_user.id)
    )
    all_fds = result_fd_all.scalars().all()
    active_fds = [f for f in all_fds if f.status in ("Active", "Due Soon")]

    total_active_fds = len(active_fds)
    total_fd_amount = sum(Decimal(str(f.fd_amount)) for f in active_fds)

    # Monthly interest from all active FDs
    total_monthly_fd_interest = sum(Decimal(str(f.monthly_interest or 0)) for f in active_fds)

    # Total expected interest at maturity for all active FDs
    total_expected_fd_interest = Decimal("0")
    total_fd_maturity_amount = Decimal("0")
    for f in active_fds:
        tenure_months = ((f.maturity_date.year - f.start_date.year) * 12
                         + (f.maturity_date.month - f.start_date.month))
        if tenure_months <= 0:
            tenure_months = 12
        monthly = Decimal(str(f.monthly_interest or 0))
        fd_total_interest = (monthly * tenure_months).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        total_expected_fd_interest += fd_total_interest
        total_fd_maturity_amount += Decimal(str(f.fd_amount)) + fd_total_interest

    # Maturing this/next month
    maturing_this_month = sum(
        1 for f in all_fds
        if f.maturity_date.month == current_month and f.maturity_date.year == current_year
    )
    next_month = 1 if current_month == 12 else current_month + 1
    next_month_year = current_year + 1 if current_month == 12 else current_year
    maturing_next_month = sum(
        1 for f in all_fds
        if f.maturity_date.month == next_month and f.maturity_date.year == next_month_year
    )

    fd_summary = FDSummary(
        total_active_fds=total_active_fds,
        total_fd_amount=total_fd_amount,
        total_monthly_fd_interest=total_monthly_fd_interest,
        total_expected_fd_interest=total_expected_fd_interest,
        total_fd_maturity_amount=total_fd_maturity_amount,
        maturing_this_month=maturing_this_month,
        maturing_next_month=maturing_next_month,
    )

    # ─── 4. Alerts Section ───
    todays_collections_list = []
    upcoming_collections_list = []
    todays_maturities_list = []
    upcoming_maturities_list = []

    for b in borrowers:
        if b.status != "Pending" or not b.next_due_date:
            continue
            
        days_left = (b.next_due_date - today).days
        
        # Today's or Overdue collections
        if days_left <= 0:
            due_label = "Today" if days_left == 0 else f"Overdue by {-days_left} days"
            todays_collections_list.append(AlertItem(
                id=b.id,
                type="loan",
                client_name=b.name,
                phone=b.phone,
                amount=b.monthly_interest,
                due_date=due_label,
                message=f"Collect ₹{b.monthly_interest:,.2f} interest from {b.name} ({due_label})."
            ))
        # Upcoming collections (next 3 days)
        elif 0 < days_left <= 3:
            upcoming_collections_list.append(AlertItem(
                id=b.id,
                type="loan",
                client_name=b.name,
                phone=b.phone,
                amount=b.monthly_interest,
                due_date=f"In {days_left} days",
                message=f"Collect ₹{b.monthly_interest:,.2f} interest from {b.name} in {days_left} days."
            ))

    for f in active_fds:
        days_to_maturity = (f.maturity_date - today).days
        if days_to_maturity == 0:
            todays_maturities_list.append(AlertItem(
                id=f.id,
                type="fd",
                client_name=f.client_name,
                phone=f.phone,
                amount=f.fd_amount,
                due_date="Today",
                message=f"{f.client_name} FD matures today. Amount: ₹{f.fd_amount:,.2f}"
            ))
        elif 0 < days_to_maturity <= 30:
            upcoming_maturities_list.append(AlertItem(
                id=f.id,
                type="fd",
                client_name=f.client_name,
                phone=f.phone,
                amount=f.fd_amount,
                due_date=f"In {days_to_maturity} days",
                message=f"{f.client_name} FD matures in {days_to_maturity} days."
            ))

    alerts = DashboardAlerts(
        todays_collections=todays_collections_list,
        upcoming_collections=upcoming_collections_list,
        todays_maturities=todays_maturities_list,
        upcoming_maturities=upcoming_maturities_list,
    )

    # ─── 5. Monthly Trend (Current Year) ───
    months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    trend_dict: dict[int, Decimal] = {}
    for b in borrowers:
        for p in b.payments:
            if p.payment_date.year == current_year:
                m = p.payment_date.month
                trend_dict[m] = trend_dict.get(m, Decimal("0")) + Decimal(str(p.payment_amount))

    monthly_trend = [
        ChartDataPoint(label=m_name, value=trend_dict.get(m_idx, Decimal("0")))
        for m_idx, m_name in enumerate(months, start=1)
    ]

    # ─── 6. Yearly Trend (Last 5 Years) ───
    y_trend_dict: dict[int, Decimal] = {}
    for b in borrowers:
        for p in b.payments:
            y = p.payment_date.year
            if y >= current_year - 4:
                y_trend_dict[y] = y_trend_dict.get(y, Decimal("0")) + Decimal(str(p.payment_amount))

    yearly_trend = [
        ChartDataPoint(label=str(y), value=y_trend_dict.get(y, Decimal("0")))
        for y in range(current_year - 4, current_year + 1)
    ]

    # ─── 7. Income Distribution ───
    fd_est_income = total_monthly_fd_interest  # Use actual calculated monthly FD interest
    income_distribution = IncomeDistribution(
        loans=this_month_interest,
        fds=fd_est_income,
    )

    # ─── 8. Loan Status Breakdown ───
    loan_status_breakdown = LoanStatusBreakdown(
        pending=active_borrowers,
        completed=completed_borrowers,
    )

    # ─── 9. Recent Activity Feed ───
    recent_activity: List[RecentActivityItem] = []

    # Collect all payments as activities
    for b in borrowers:
        for p in b.payments:
            if p.payment_type == "full_settlement":
                recent_activity.append(RecentActivityItem(
                    id=p.id,
                    type="loan_completed",
                    borrower_name=b.name,
                    amount=Decimal(str(p.payment_amount)),
                    date=p.payment_date.isoformat(),
                    description=f"Collected ₹{p.payment_amount:,.2f} from {b.name} (Full Settlement — Principal ₹{b.loan_amount:,.2f} + Interest)"
                ))
            else:
                recent_activity.append(RecentActivityItem(
                    id=p.id,
                    type="interest_collected",
                    borrower_name=b.name,
                    amount=Decimal(str(p.payment_amount)),
                    date=p.payment_date.isoformat(),
                    description=f"Collected ₹{p.payment_amount:,.2f} interest from {b.name}"
                ))

    # Active loans as "loan_given" events (use created_at or start_date)
    for b in borrowers:
        recent_activity.append(RecentActivityItem(
            id=b.id,
            type="loan_given",
            borrower_name=b.name,
            amount=Decimal(str(b.loan_amount)),
            date=b.start_date.isoformat(),
            description=f"Lent ₹{b.loan_amount:,.2f} to {b.name} @ {b.interest_rate}% monthly"
        ))

    # Sort by date descending (most recent first)
    recent_activity.sort(key=lambda x: x.date, reverse=True)
    # Limit to last 50 entries
    recent_activity = recent_activity[:50]

    # ─── 10. Money Flow Summary ───
    total_money_out = total_money_lent + total_fd_amount  # Money deployed
    total_money_in = Decimal("0")
    # All actual payments received
    for b in borrowers:
        for p in b.payments:
            total_money_in += Decimal(str(p.payment_amount))

    net_profit = total_interest_earned + total_expected_fd_interest
    active_investments = active_money_lent + total_fd_amount

    money_flow = MoneyFlowSummary(
        total_money_out=total_money_out,
        total_money_in=total_money_in,
        net_profit=net_profit,
        active_investments=active_investments,
    )

    return DashboardResponse(
        loan_summary=loan_summary,
        fd_summary=fd_summary,
        alerts=alerts,
        monthly_trend=monthly_trend,
        yearly_trend=yearly_trend,
        income_distribution=income_distribution,
        loan_status_breakdown=loan_status_breakdown,
        recent_activity=recent_activity,
        money_flow=money_flow,
    )
