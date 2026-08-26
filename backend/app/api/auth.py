from datetime import timedelta
from fastapi import APIRouter, Depends, HTTPException, status, Query
from fastapi.security import OAuth2PasswordRequestForm
from fastapi.responses import HTMLResponse
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from app.core.database import get_db
from app.core.security import (
    get_password_hash, verify_password, create_access_token,
    hash_mpin, verify_mpin,
    create_email_verification_token, decode_email_verification_token
)
from app.models.user import User
from app.schemas.user import UserCreate, UserResponse, Token, MPINSetup, MPINVerify, ResendVerification, ForgotPassword, ResetPassword
from app.services.email_service import send_verification_email
import random
import string
from datetime import datetime, timezone
from app.api.deps import get_current_user

router = APIRouter(prefix="/auth", tags=["Authentication"])

@router.post("/register", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
async def register(user_in: UserCreate, db: AsyncSession = Depends(get_db)):
    """Register a new admin user (finance agent).
    
    Password requirements: 8+ characters, 1 uppercase, 1 number, 1 special character.
    Sends an email verification link after registration.
    """
    # Check if user already exists
    result = await db.execute(select(User).filter(User.email == user_in.email))
    existing_user = result.scalars().first()
    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email already registered"
        )
    
    # Hash password and store user
    hashed_pwd = get_password_hash(user_in.password)
    new_user = User(
        email=user_in.email,
        hashed_password=hashed_pwd,
        full_name=user_in.full_name,
        phone=user_in.phone,
        is_active=True,
        is_email_verified=False,
        auth_provider="local"
    )
    db.add(new_user)
    await db.flush()  # Populate ID
    await db.refresh(new_user)  # Load server_default columns (created_at)
    
    # Send verification email (non-blocking — don't fail registration if email fails)
    try:
        token = create_email_verification_token(new_user.email)
        send_verification_email(new_user.email, token)
    except Exception as e:
        print(f"[WARN] Could not send verification email: {e}")
    
    return new_user

@router.post("/login", response_model=Token)
async def login(
    form_data: OAuth2PasswordRequestForm = Depends(),
    db: AsyncSession = Depends(get_db)
):
    """Authenticate agent and return JWT token."""
    # Find user by email (username field in form_data)
    result = await db.execute(select(User).filter(User.email == form_data.username))
    user = result.scalars().first()
    
    if not user or not user.hashed_password or not verify_password(form_data.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Inactive user"
        )
        
    # Generate access token
    access_token = create_access_token(subject=user.email)
    return {"access_token": access_token, "token_type": "bearer"}

# --- Email Verification ---

@router.get("/verify-email", response_class=HTMLResponse)
async def verify_email(token: str = Query(...), db: AsyncSession = Depends(get_db)):
    """Verify user email via the signed token link. Returns a styled HTML success/error page."""
    email = decode_email_verification_token(token)
    if not email:
        return HTMLResponse(content=_verification_html("Verification Failed", 
            "This link is invalid or has expired. Please request a new verification email.", False), status_code=400)
    
    result = await db.execute(select(User).filter(User.email == email))
    user = result.scalars().first()
    
    if not user:
        return HTMLResponse(content=_verification_html("User Not Found", 
            "No account found for this email address.", False), status_code=404)
    
    if user.is_email_verified:
        return HTMLResponse(content=_verification_html("Already Verified", 
            "Your email is already verified. You can close this page and use the app.", True))
    
    user.is_email_verified = True
    await db.commit()
    
    return HTMLResponse(content=_verification_html("Email Verified! ✅", 
        "Your email has been successfully verified. You can now close this page and use the Finance Manager app.", True))

@router.post("/resend-verification")
async def resend_verification(data: ResendVerification, db: AsyncSession = Depends(get_db)):
    """Resend the email verification link."""
    result = await db.execute(select(User).filter(User.email == data.email))
    user = result.scalars().first()
    
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    
    if user.is_email_verified:
        return {"message": "Email is already verified"}
    
    token = create_email_verification_token(user.email)
    sent = send_verification_email(user.email, token)
    
    if not sent:
        raise HTTPException(status_code=500, detail="Failed to send verification email. Check SMTP config.")
    
    return {"message": "Verification email sent successfully"}

@router.get("/check-verification")
async def check_verification(email: str = Query(...), db: AsyncSession = Depends(get_db)):
    """Check if an email is verified (for polling from the app)."""
    result = await db.execute(select(User).filter(User.email == email))
    user = result.scalars().first()
    
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    
    return {"is_verified": user.is_email_verified}

# --- MPIN ---

@router.post("/setup-mpin")
async def setup_mpin(
    data: MPINSetup,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Set up MPIN for quick login (4 or 6 digits)."""
    current_user.mpin_hash = hash_mpin(data.mpin)
    await db.commit()
    return {"message": "MPIN set successfully"}

@router.post("/verify-mpin", response_model=Token)
async def verify_mpin_endpoint(data: MPINVerify, db: AsyncSession = Depends(get_db)):
    """Verify MPIN and return a fresh JWT token for quick login."""
    result = await db.execute(select(User).filter(User.email == data.email))
    user = result.scalars().first()
    
    if not user or not user.mpin_hash:
        raise HTTPException(status_code=401, detail="MPIN not set or invalid user")
    
    if not verify_mpin(data.mpin, user.mpin_hash):
        raise HTTPException(status_code=401, detail="Incorrect MPIN")
    
    access_token = create_access_token(subject=user.email)
    return {"access_token": access_token, "token_type": "bearer"}


def _verification_html(title: str, message: str, success: bool) -> str:
    """Generate a styled HTML page for email verification results."""
    color = "#22C55E" if success else "#EF4444"
    icon = "✅" if success else "❌"
    return f"""
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>{title} - Finance Manager</title>
        <style>
            body {{ font-family: 'Segoe UI', Arial, sans-serif; background: #0B0F19; color: #F8FAFC; margin: 0; padding: 0; display: flex; justify-content: center; align-items: center; min-height: 100vh; }}
            .card {{ background: #1E293B; border-radius: 24px; padding: 48px 40px; max-width: 480px; text-align: center; box-shadow: 0 8px 32px rgba(0,0,0,0.4); }}
            .icon {{ font-size: 64px; margin-bottom: 16px; }}
            h1 {{ color: {color}; font-size: 24px; margin-bottom: 16px; }}
            p {{ color: #94A3B8; line-height: 1.7; font-size: 15px; }}
        </style>
    </head>
    <body>
        <div class="card">
            <div class="icon">{icon}</div>
            <h1>{title}</h1>
            <p>{message}</p>
        </div>
    </body>
    </html>
    """

# --- Password Reset ---

@router.post("/forgot-password")
async def forgot_password(data: ForgotPassword, db: AsyncSession = Depends(get_db)):
    """Generate a 6-digit OTP and send it via email for password reset."""
    result = await db.execute(select(User).filter(User.email == data.email))
    user = result.scalars().first()
    
    if not user:
        # Don't reveal if email exists, just return success
        return {"message": "If an account with that email exists, we have sent a password reset OTP."}
    
    # Generate 6-digit OTP
    otp = ''.join(random.choices(string.digits, k=6))
    
    # Store OTP and expiry (10 minutes)
    user.reset_otp = otp
    user.reset_otp_expires_at = datetime.now(timezone.utc) + timedelta(minutes=10)
    await db.commit()
    
    # FOR TESTING: Print OTP to console
    print(f"\n{'='*40}\n[TEST OTP] The OTP for {data.email} is: {otp}\n{'='*40}\n")
    
    # Send email (in real app, use an email template for this)
    try:
        from app.services.email_service import send_email
        send_email(
            to_email=user.email,
            subject="Password Reset OTP",
            html_content=f"<h3>Password Reset</h3><p>Your OTP for resetting your password is: <strong>{otp}</strong></p><p>This OTP is valid for 10 minutes.</p>"
        )
    except Exception as e:
        print(f"[WARN] Failed to send OTP email: {e}")
        raise HTTPException(status_code=500, detail="Failed to send OTP email")
        
    return {"message": "If an account with that email exists, we have sent a password reset OTP."}

@router.post("/reset-password")
async def reset_password(data: ResetPassword, db: AsyncSession = Depends(get_db)):
    """Verify OTP and update the user's password."""
    result = await db.execute(select(User).filter(User.email == data.email))
    user = result.scalars().first()
    
    if not user or not user.reset_otp or user.reset_otp != data.otp:
        raise HTTPException(status_code=400, detail="Invalid OTP")
        
    if user.reset_otp_expires_at:
        # Check if expired
        now = datetime.now(timezone.utc)
        # Ensure timezone info is attached
        expiry = user.reset_otp_expires_at
        if expiry.tzinfo is None:
            expiry = expiry.replace(tzinfo=timezone.utc)
            
        if now > expiry:
            raise HTTPException(status_code=400, detail="OTP has expired")
            
    # Hash new password
    hashed_pwd = get_password_hash(data.new_password)
    user.hashed_password = hashed_pwd
    user.reset_otp = None
    user.reset_otp_expires_at = None
    
    await db.commit()
    return {"message": "Password reset successfully. You can now login."}
