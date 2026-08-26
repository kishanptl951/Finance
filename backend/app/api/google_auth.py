"""Google Sign-In authentication endpoint."""
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from google.oauth2 import id_token
from google.auth.transport import requests as google_requests
from app.core.database import get_db
from app.core.config import settings
from app.core.security import create_access_token
from app.models.user import User
from app.schemas.user import UserCreateGoogle, Token

router = APIRouter(prefix="/auth", tags=["Google Authentication"])

@router.post("/google", response_model=Token)
async def google_sign_in(data: UserCreateGoogle, db: AsyncSession = Depends(get_db)):
    """Authenticate or register a user via Google Sign-In.
    
    Accepts a Google ID token, verifies it, and returns a JWT.
    Creates a new user if one doesn't exist for that Google account.
    Google users are automatically email-verified.
    """
    try:
        # Verify the Google ID token
        idinfo = id_token.verify_oauth2_token(
            data.google_id_token,
            google_requests.Request(),
            settings.GOOGLE_CLIENT_ID
        )
    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid Google token"
        )
    
    google_id = idinfo.get("sub")
    email = idinfo.get("email")
    name = idinfo.get("name")
    
    if not email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Google account has no email"
        )
    
    # Check if user exists by google_id or email
    result = await db.execute(
        select(User).filter((User.google_id == google_id) | (User.email == email))
    )
    user = result.scalars().first()
    
    if user:
        # Link Google ID if user exists but signed up locally
        if not user.google_id:
            user.google_id = google_id
            user.is_email_verified = True  # Google verified
        await db.commit()
    else:
        # Create new user
        user = User(
            email=email,
            full_name=name,
            google_id=google_id,
            auth_provider="google",
            is_active=True,
            is_email_verified=True,  # Google accounts are pre-verified
        )
        db.add(user)
        await db.flush()
        await db.refresh(user)
    
    access_token = create_access_token(subject=user.email)
    return {"access_token": access_token, "token_type": "bearer"}
