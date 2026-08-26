from sqlalchemy import Column, Integer, String, Boolean, DateTime
from sqlalchemy.sql import func
from sqlalchemy.orm import relationship
from app.core.database import Base

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    email = Column(String(255), unique=True, index=True, nullable=False)
    hashed_password = Column(String(255), nullable=True)  # Nullable for Google-only users
    full_name = Column(String(255), nullable=True)
    phone = Column(String(50), nullable=True)
    is_active = Column(Boolean, default=True)
    is_email_verified = Column(Boolean, default=False)
    auth_provider = Column(String(50), default="local")  # 'local' or 'google'
    google_id = Column(String(255), nullable=True, unique=True)
    mpin_hash = Column(String(255), nullable=True)
    reset_otp = Column(String(10), nullable=True)
    reset_otp_expires_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    # Relationships
    borrowers = relationship("Borrower", back_populates="user", cascade="all, delete-orphan")
    fds = relationship("FD", back_populates="user", cascade="all, delete-orphan")
