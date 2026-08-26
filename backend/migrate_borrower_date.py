import pymysql
import datetime

conn = pymysql.connect(host='127.0.0.1', user='root', password='Kishanpatel1.', port=3306, database='finance_portfolio')
cur = conn.cursor()

try:
    cur.execute("SHOW COLUMNS FROM borrowers LIKE 'start_date'")
    if not cur.fetchone():
        print("Adding start_date column...")
        cur.execute("ALTER TABLE borrowers ADD COLUMN start_date DATE NOT NULL DEFAULT (CURRENT_DATE)")
        conn.commit()
        
        # Backfill start_date using due_date if it exists
        cur.execute("SHOW COLUMNS FROM borrowers LIKE 'due_date'")
        if cur.fetchone():
            cur.execute("SELECT id, due_date FROM borrowers")
            rows = cur.fetchall()
            now = datetime.datetime.now()
            for r in rows:
                bid = r[0]
                dd = r[1]
                if dd is None:
                    continue
                try:
                    # Create a date with current year/month and the due_date day
                    d = datetime.date(now.year, now.month, dd)
                except ValueError:
                    # If dd is 31 and month is Feb, etc., just use today
                    d = now.date()
                cur.execute("UPDATE borrowers SET start_date = %s WHERE id = %s", (d, bid))
            conn.commit()
            
            print("Dropping due_date column...")
            cur.execute("ALTER TABLE borrowers DROP COLUMN due_date")
            conn.commit()
            print("Migration completed.")
        else:
            print("start_date added, but due_date already dropped.")
    else:
        print("Migration already applied.")
finally:
    conn.close()
