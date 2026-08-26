from pydantic import BaseModel, Field, model_validator
from typing import Optional, List
from decimal import Decimal, ROUND_HALF_UP
from datetime import date, datetime

class FDBase(BaseModel):
    client_name: str
    phone: str
    bank_name: str
    fd_amount: Decimal = Field(..., max_digits=15, decimal_places=2)
    interest_rate: Decimal = Field(..., max_digits=5, decimal_places=2)
    start_date: date
    maturity_date: date
    status: str = "Active" # 'Active', 'Due Soon', 'Renewed', 'Completed'
    notes: Optional[str] = None

class FDCreate(FDBase):
    monthly_interest: Optional[Decimal] = None  # Auto-calculated by backend if not provided

class FDUpdate(BaseModel):
    client_name: Optional[str] = None
    phone: Optional[str] = None
    bank_name: Optional[str] = None
    fd_amount: Optional[Decimal] = None
    interest_rate: Optional[Decimal] = None
    start_date: Optional[date] = None
    maturity_date: Optional[date] = None
    status: Optional[str] = None
    notes: Optional[str] = None

class FDResponse(FDBase):
    id: int
    user_id: int
    monthly_interest: Decimal
    total_interest: Decimal = Decimal("0")
    maturity_amount: Decimal = Decimal("0")
    created_at: datetime

    @model_validator(mode="after")
    def compute_interest_fields(self):
        """Compute total_interest and maturity_amount from stored data."""
        if self.start_date and self.maturity_date and self.fd_amount and self.interest_rate:
            # Calculate tenure in months
            months = ((self.maturity_date.year - self.start_date.year) * 12
                      + (self.maturity_date.month - self.start_date.month))
            if months <= 0:
                months = 12  # Fallback to 1 year

            monthly = (self.fd_amount * self.interest_rate / 100 / 12).quantize(
                Decimal("0.01"), rounding=ROUND_HALF_UP
            )
            self.total_interest = (monthly * months).quantize(
                Decimal("0.01"), rounding=ROUND_HALF_UP
            )
            self.maturity_amount = (self.fd_amount + self.total_interest).quantize(
                Decimal("0.01"), rounding=ROUND_HALF_UP
            )
        return self

    class Config:
        from_attributes = True

class FDRenewRequest(BaseModel):
    new_interest_rate: Optional[Decimal] = None
    new_tenure_months: Optional[int] = None

class InterestScheduleItem(BaseModel):
    month: int
    month_label: str  # e.g. "Jul 2026"
    interest: Decimal
    cumulative_interest: Decimal
    balance: Decimal  # principal + cumulative interest

class InterestScheduleResponse(BaseModel):
    fd_id: int
    client_name: str
    fd_amount: Decimal
    interest_rate: Decimal
    monthly_interest: Decimal
    tenure_months: int
    total_interest: Decimal
    maturity_amount: Decimal
    schedule: List[InterestScheduleItem]
