import pymysql

conn = pymysql.connect(host='127.0.0.1', user='root', password='Kishanpatel1.', port=3306, database='finance_portfolio')
cur = conn.cursor()

# Check if interest_rate column exists in borrowers table
cur.execute("SHOW COLUMNS FROM borrowers LIKE 'interest_rate'")
result = cur.fetchone()

if result is None:
    print("Adding interest_rate column to borrowers table...")
    cur.execute("ALTER TABLE borrowers ADD COLUMN interest_rate DECIMAL(5,2) NOT NULL DEFAULT 0 AFTER loan_amount")
    conn.commit()
    
    # Backfill: calculate interest_rate from existing monthly_interest and loan_amount
    # interest_rate = (monthly_interest / loan_amount) * 100
    cur.execute("""
        UPDATE borrowers 
        SET interest_rate = CASE 
            WHEN loan_amount > 0 THEN ROUND((monthly_interest / loan_amount) * 100, 2)
            ELSE 0 
        END
    """)
    conn.commit()
    print(f"Column added and {cur.rowcount} existing rows backfilled.")
else:
    print("interest_rate column already exists in borrowers table.")

conn.close()
