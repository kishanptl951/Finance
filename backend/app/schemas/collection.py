from pydantic import BaseModel, Field
from datetime import date
from decimal import Decimal

class BorrowerPaymentBase(BaseModel):
    payment_amount: Decimal = Field(..., max_digits=15, decimal_places=2)
    payment_date: date
    payment_type: str = "interest_only"  # 'interest_only' or 'full_settlement'
    status: str = "Done"

class BorrowerPaymentCreate(BorrowerPaymentBase):
    borrower_id: int

class BorrowerPaymentResponse(BorrowerPaymentBase):
    id: int
    borrower_id: int

    class Config:
        from_attributes = True
