from sqlalchemy import Column, Integer, ForeignKey, Date, Numeric, String
from sqlalchemy.orm import relationship
from app.core.database import Base

class BorrowerPayment(Base):
    __tablename__ = "borrower_payments"

    id = Column(Integer, primary_key=True, index=True)
    borrower_id = Column(Integer, ForeignKey("borrowers.id", ondelete="CASCADE"), nullable=False)
    payment_amount = Column(Numeric(15, 2), nullable=False)
    payment_date = Column(Date, nullable=False)
    payment_type = Column(String(50), default="interest_only")  # 'interest_only' or 'full_settlement'
    status = Column(String(50), default="Done") # 'Done', 'Pending'

    # Relationships
    borrower = relationship("Borrower", back_populates="payments")
