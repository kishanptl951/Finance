import requests
try:
    resp = requests.post("http://localhost:8000/auth/forgot-password", json={"email": "kishanptl951@gmail.com"})
    print(f"Status: {resp.status_code}")
    print(f"Response: {resp.text}")
except Exception as e:
    print(f"Error: {e}")
