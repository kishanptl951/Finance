from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.core.config import settings
from app.api import auth, borrowers, fds, dashboard, settings as settings_api

app = FastAPI(
    title="Finance Portfolio Management API",
    description="Backend API for managing private loans, payments, and FDs.",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc"
)

# CORS middleware config to allow Flutter connection (web/local hosts)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include API Routers
app.include_router(auth.router, prefix="/api")
app.include_router(borrowers.router, prefix="/api")
app.include_router(fds.router, prefix="/api")
app.include_router(dashboard.router, prefix="/api")
app.include_router(settings_api.router, prefix="/api")

@app.get("/")
def read_root():
    return {
        "status": "online",
        "message": "Finance Portfolio Management API is running. Go to /docs for API documentation."
    }
