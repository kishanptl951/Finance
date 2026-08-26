from sqlalchemy import Column, Integer, String, Text, Numeric, ForeignKey, DateTime, Date
from sqlalchemy.sql import func
from sqlalchemy.orm import relationship
from app.core.database import Base

class Borrower(Base):
    __tablename__ = "borrowers"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    name = Column(String(255), nullable=False)
    phone = Column(String(50), nullable=False)
    guarantor_name = Column(String(255), nullable=True)
    guarantor_phone = Column(String(50), nullable=True)
    address = Column(Text, nullable=True)
    loan_amount = Column(Numeric(15, 2), nullable=False)
    interest_rate = Column(Numeric(5, 2), nullable=False, default=0)
    monthly_interest = Column(Numeric(15, 2), nullable=False)
    start_date = Column(Date, nullable=False) # Date when loan was given
    next_due_date = Column(Date, nullable=False) # The next date when interest or principal is due
    expected_end_date = Column(Date, nullable=True) # Expected end date (None = Until Closed)
    notes = Column(Text, nullable=True)
    status = Column(String(50), default="Pending") # 'Pending', 'Completed'
    renewal_count = Column(Integer, default=0)  # How many times loan was renewed (interest-only paid)
    total_interest_earned = Column(Numeric(15, 2), default=0)  # Cumulative interest collected
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    # Relationships
    user = relationship("User", back_populates="borrowers")
    payments = relationship("BorrowerPayment", back_populates="borrower", cascade="all, delete-orphan")
