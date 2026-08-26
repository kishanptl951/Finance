from pydantic import BaseModel
from typing import List, Dict, Optional
from decimal import Decimal
from datetime import date
from app.schemas.borrower import BorrowerResponse
from app.schemas.fd import FDResponse

class LoanSummary(BaseModel):
    total_borrowers: int
    active_borrowers: int
    completed_borrowers: int
    total_money_lent: Decimal
    active_money_lent: Decimal          # Currently outstanding principal
    total_interest_earned: Decimal       # All interest collected so far
    expected_monthly_interest: Decimal   # Monthly interest from active loans
    expected_total_interest: Decimal     # Total interest expected from all active loans
    expected_total_collection: Decimal   # Active principal + expected interest
    principal_collected_back: Decimal    # Principal returned from completed loans
    this_month_interest: Decimal
    this_year_interest: Decimal
    pending_collections: Decimal

class FDSummary(BaseModel):
    total_active_fds: int
    total_fd_amount: Decimal
    total_monthly_fd_interest: Decimal    # Sum of monthly interest from all active FDs
    total_expected_fd_interest: Decimal   # Total interest expected at maturity
    total_fd_maturity_amount: Decimal     # Total maturity value of all active FDs
    maturing_this_month: int
    maturing_next_month: int

class AlertItem(BaseModel):
    id: int
    type: str # 'loan' or 'fd'
    client_name: str
    phone: str
    amount: Decimal
    due_date: str # Date formatted or day information
    message: str

class DashboardAlerts(BaseModel):
    todays_collections: List[AlertItem]
    upcoming_collections: List[AlertItem]
    todays_maturities: List[AlertItem]
    upcoming_maturities: List[AlertItem]

class ChartDataPoint(BaseModel):
    label: str # e.g. "Jan", "Feb" or "2026"
    value: Decimal

class IncomeDistribution(BaseModel):
    loans: Decimal
    fds: Decimal

class LoanStatusBreakdown(BaseModel):
    pending: int = 0
    completed: int = 0

class RecentActivityItem(BaseModel):
    id: int
    type: str              # 'interest_collected', 'loan_completed', 'loan_given', 'fd_renewed', 'fd_broken'
    borrower_name: str
    amount: Decimal
    date: str
    description: str

class MoneyFlowSummary(BaseModel):
    total_money_out: Decimal        # Total money lent + FD investments
    total_money_in: Decimal         # All collections (interest + principal returned)
    net_profit: Decimal             # Total interest earned (loans + FDs)
    active_investments: Decimal     # Currently deployed capital (active loans + active FDs)

class DashboardResponse(BaseModel):
    loan_summary: LoanSummary
    fd_summary: FDSummary
    alerts: DashboardAlerts
    monthly_trend: List[ChartDataPoint]
    yearly_trend: List[ChartDataPoint]
    income_distribution: IncomeDistribution
    loan_status_breakdown: LoanStatusBreakdown
    recent_activity: List[RecentActivityItem]
    money_flow: MoneyFlowSummary
