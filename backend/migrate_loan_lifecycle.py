import pymysql

conn = pymysql.connect(host='127.0.0.1', user='root', password='Kishanpatel1.', port=3306, database='finance_portfolio')
cur = conn.cursor()

try:
    # 1. Borrowers table
    cur.execute("SHOW COLUMNS FROM borrowers LIKE 'renewal_count'")
    if not cur.fetchone():
        print("Adding renewal_count to borrowers...")
        cur.execute("ALTER TABLE borrowers ADD COLUMN renewal_count INT NOT NULL DEFAULT 0 AFTER status")
        
    cur.execute("SHOW COLUMNS FROM borrowers LIKE 'total_interest_earned'")
    if not cur.fetchone():
        print("Adding total_interest_earned to borrowers...")
        cur.execute("ALTER TABLE borrowers ADD COLUMN total_interest_earned DECIMAL(15,2) NOT NULL DEFAULT 0 AFTER renewal_count")

    cur.execute("SHOW COLUMNS FROM borrowers LIKE 'next_due_date'")
    if not cur.fetchone():
        print("Adding next_due_date to borrowers...")
        cur.execute("ALTER TABLE borrowers ADD COLUMN next_due_date DATE NOT NULL DEFAULT (CURRENT_DATE) AFTER start_date")

    cur.execute("SHOW COLUMNS FROM borrowers LIKE 'expected_end_date'")
    if not cur.fetchone():
        print("Adding expected_end_date to borrowers...")
        cur.execute("ALTER TABLE borrowers ADD COLUMN expected_end_date DATE NULL AFTER next_due_date")

    print("Updating existing 'Done' statuses to 'Pending'...")
    cur.execute("UPDATE borrowers SET status = 'Pending' WHERE status = 'Done'")

    # 2. Borrower Payments table
    cur.execute("SHOW COLUMNS FROM borrower_payments LIKE 'payment_type'")
    if not cur.fetchone():
        print("Adding payment_type to borrower_payments...")
        cur.execute("ALTER TABLE borrower_payments ADD COLUMN payment_type VARCHAR(50) NOT NULL DEFAULT 'interest_only' AFTER payment_date")

    conn.commit()
    print("Migration completed successfully.")
except Exception as e:
    print(f"Error during migration: {e}")
    conn.rollback()
finally:
    conn.close()
