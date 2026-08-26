import pymysql

conn = pymysql.connect(host='127.0.0.1', user='root', password='Kishanpatel1.', port=3306, database='finance_portfolio')
cur = conn.cursor()

# Check if column exists
cur.execute("SHOW COLUMNS FROM fds LIKE 'monthly_interest'")
result = cur.fetchone()

if result is None:
    print("Adding monthly_interest column...")
    cur.execute("ALTER TABLE fds ADD COLUMN monthly_interest DECIMAL(15,2) NOT NULL DEFAULT 0 AFTER interest_rate")
    conn.commit()
    
    # Update existing rows with calculated values
    cur.execute("UPDATE fds SET monthly_interest = ROUND(fd_amount * interest_rate / 100 / 12, 2)")
    conn.commit()
    print(f"Column added and {cur.rowcount} existing rows updated.")
else:
    print("Column already exists.")

conn.close()
