from pydantic import BaseModel, Field, model_validator
from typing import Optional, List
from decimal import Decimal
from datetime import datetime, date
from app.schemas.collection import BorrowerPaymentResponse

class PartialPaymentRequest(BaseModel):
    interest_amount: Decimal = Field(..., max_digits=15, decimal_places=2)
    principal_amount: Decimal = Field(..., max_digits=15, decimal_places=2)

class BorrowerBase(BaseModel):
    name: str
    phone: str
    guarantor_name: Optional[str] = None
    guarantor_phone: Optional[str] = None
    address: Optional[str] = None
    loan_amount: Decimal = Field(..., max_digits=15, decimal_places=2)
    interest_rate: Decimal = Field(..., max_digits=5, decimal_places=2)  # Interest rate in %
    start_date: date
    expected_end_date: Optional[date] = None
    notes: Optional[str] = None
    status: str = "Pending" # 'Pending', 'Completed'

class BorrowerCreate(BorrowerBase):
    monthly_interest: Optional[Decimal] = None  # Auto-calculated by backend if not provided

class BorrowerUpdate(BaseModel):
    name: Optional[str] = None
    phone: Optional[str] = None
    guarantor_name: Optional[str] = None
    guarantor_phone: Optional[str] = None
    address: Optional[str] = None
    loan_amount: Optional[Decimal] = None
    interest_rate: Optional[Decimal] = None
    monthly_interest: Optional[Decimal] = None
    start_date: Optional[date] = None
    expected_end_date: Optional[date] = None
    next_due_date: Optional[date] = None
    notes: Optional[str] = None
    status: Optional[str] = None

class BorrowerResponse(BorrowerBase):
    id: int
    user_id: int
    monthly_interest: Decimal
    yearly_interest: Decimal = Decimal("0")
    next_due_date: date
    renewal_count: int = 0
    total_interest_earned: Decimal = Decimal("0")
    created_at: datetime
    payments: List[BorrowerPaymentResponse] = []

    @model_validator(mode="after")
    def compute_yearly(self):
        """Auto-compute yearly interest from monthly interest."""
        if self.monthly_interest:
            self.yearly_interest = self.monthly_interest * 12
        return self

    class Config:
        from_attributes = True

