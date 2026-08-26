# Finance Portfolio Management Application

A professional, high-performance cross-platform mobile application (iOS & Android) for financial agents to manage private loans and Fixed Deposits (FDs). 

Built using a **clean layered architecture** to ensure visual excellence, premium animations, and simple daily workflows.

---

## 🛠️ Technology Stack

- **Frontend**: Flutter 3.x (Dart) using Riverpod 2.x for state management and `fl_chart` for statistics.
- **Backend**: FastAPI (Python 3.12) with SQLAlchemy asynchronous ORM.
- **Database**: MySQL 2022.
- **Authentication**: JWT token-based secure auth.

---

## 📂 Project Structure

```text
d:/Finance/
├── backend/
│   ├── app/
│   │   ├── api/          # Route handlers (auth, borrowers, fds, settings, dashboard)
│   │   ├── core/         # Config, Security, Database connection settings
│   │   ├── models/       # SQLAlchemy tables (User, Borrower, Payment, FD, Notification)
│   │   ├── schemas/      # Pydantic validation schemas
│   │   └── main.py       # FastAPI application entry point
│   ├── requirements.txt  # Python server dependencies
│   └── .env              # Local configurations (MySQL URL, JWT secrets)
│
└── frontend/
    ├── lib/
    │   ├── core/         # Color palettes, theme systems, networking (Dio)
    │   ├── features/     # Feature-based folder structure (auth, dashboard, loans, fds, settings)
    │   └── main.dart     # Flutter application entry point
    └── pubspec.yaml      # Dart package dependencies
```

---

## 🚀 Getting Started

### 1. Database Setup

Ensure your local **MySQL 2022** server is running. Create a schema called `finance_portfolio` or modify the credentials in `backend/.env`.

```sql
CREATE DATABASE IF NOT EXISTS finance_portfolio;
```

### 2. Backend Setup & Run

From the root workspace directory `d:\Finance\`:

1. Activate the Python virtual environment:
   - **PowerShell**: `.\backend\venv\Scripts\Activate.ps1`
   - **CMD**: `.\backend\venv\Scripts\activate.bat`

2. Run the database table initialization script:
   ```bash
   cd backend
   venv/Scripts/python -m app.core.init_db
   ```

3. Start the FastAPI development server:
   ```bash
   venv/Scripts/uvicorn app.main:app --reload
   ```
   - The API documentation will be available at: [http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs) (Swagger UI).

### 3. Frontend Setup & Run (Flutter)

Ensure you have the Flutter SDK installed on your system.

1. Navigate to the frontend directory:
   ```bash
   cd frontend
   ```

2. Fetch pub packages:
   ```bash
   flutter pub get
   ```

3. Run the application on an emulator or connected device:
   ```bash
   flutter run
   ```

---

## 📊 Core Features

1. **Dashboard & Analytics**: Complete overview of active loans, monthly/yearly interest income, pending collections, and maturing FDs.
2. **Borrower Management**: Mark payment status (Red for Pending, Green for Done), which auto-generates payment date logs and updates monthly statistics.
3. **FD Life Cycle Tracker**: Lists FDs sorted by nearest maturity date, offering one-click renewal transitions.
4. **Local Backup & Restore**: Standardized JSON database backups that can be exported or imported from the Settings panel.
