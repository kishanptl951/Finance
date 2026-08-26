import requests
import json
from datetime import datetime

BASE_URL = "http://127.0.0.1:8000"

def test_api():
    print("--- Starting Backend API Test ---")
    
    # 1. Register User (Ignore error if already exists)
    email = "test@example.com"
    password = "Password@123"
    register_data = {
        "email": email,
        "password": password,
        "full_name": "Test User"
    }
    requests.post(f"{BASE_URL}/api/auth/register", json=register_data)
    
    # 2. Login
    print("1. Logging in...")
    login_data = {"username": email, "password": password}
    response = requests.post(f"{BASE_URL}/api/auth/login", data=login_data)
    
    if response.status_code != 200:
        print(f"Login failed: {response.text}")
        return
        
    token = response.json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}
    print("   Login successful. Got JWT token.\n")

    # 3. Add a Borrower
    print("2. Adding a Borrower (Loan: Rs.50,000 @ 2%)...")
    borrower_data = {
        "name": "John Doe",
        "phone": "9876543210",
        "loan_amount": 50000,
        "interest_rate": 2.0,
        "start_date": datetime.now().strftime("%Y-%m-%d"),
    }
    response = requests.post(f"{BASE_URL}/api/borrowers/", json=borrower_data, headers=headers)
    if response.status_code == 201:
        borrower = response.json()
        print(f"   Success! Borrower '{borrower['name']}' created with ID: {borrower['id']}")
        print(f"   Monthly Interest Calculated: Rs.{borrower['monthly_interest']}")
    else:
        print(f"   Failed: {response.text}")
        return

    # 4. Add a Fixed Deposit (FD)
    print("\n3. Adding a Fixed Deposit (FD: Rs.1,00,000 @ 6.5%)...")
    fd_data = {
        "client_name": "Jane Smith",
        "phone": "9998887770",
        "bank_name": "HDFC Bank",
        "fd_amount": 100000,
        "interest_rate": 6.5,
        "start_date": datetime.now().strftime("%Y-%m-%d"),
        "maturity_date": "2027-01-01"
    }
    response = requests.post(f"{BASE_URL}/api/fds/", json=fd_data, headers=headers)
    if response.status_code == 201:
        fd = response.json()
        print(f"   Success! FD for '{fd['client_name']}' created with ID: {fd['id']}")
        print(f"   Monthly Interest Expected: Rs.{fd['monthly_interest']}")
    else:
        print(f"   Failed: {response.text}")

    # 5. Fetch Dashboard Summary
    print("\n4. Fetching Dashboard Summary to verify totals...")
    response = requests.get(f"{BASE_URL}/api/dashboard/", headers=headers)
    if response.status_code == 200:
        dash = response.json()
        print("   Dashboard Loaded successfully:")
        print(f"     -> Total Money Lent: Rs.{dash['loan_summary']['total_money_lent']}")
        print(f"     -> Expected Monthly Interest (Loans): Rs.{dash['loan_summary']['expected_monthly_interest']}")
        print(f"     -> Total FD Amount: Rs.{dash['fd_summary']['total_fd_amount']}")
    else:
        print(f"   Failed: {response.text}")
        
    print("\n--- Backend Test Completed Successfully ---")

if __name__ == "__main__":
    test_api()
