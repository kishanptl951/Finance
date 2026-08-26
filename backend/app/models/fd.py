from sqlalchemy import Column, Integer, String, Text, Numeric, ForeignKey, Date, DateTime
from sqlalchemy.sql import func
from sqlalchemy.orm import relationship
from app.core.database import Base

class FD(Base):
    __tablename__ = "fds"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    client_name = Column(String(255), nullable=False)
    phone = Column(String(50), nullable=False)
    bank_name = Column(String(255), nullable=False)
    fd_amount = Column(Numeric(15, 2), nullable=False)
    interest_rate = Column(Numeric(5, 2), nullable=False)
    monthly_interest = Column(Numeric(15, 2), nullable=False, default=0)
    start_date = Column(Date, nullable=False)
    maturity_date = Column(Date, nullable=False)
    status = Column(String(50), default="Active") # 'Active', 'Due Soon', 'Renewed', 'Completed'
    notes = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    # Relationships
    user = relationship("User", back_populates="fds")
