import sqlite3, os, json

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()

c.execute('SELECT * FROM app_settings')
print('app_settings:', c.fetchall())

c.execute('SELECT * FROM users')
print('users:', c.fetchall())

conn.close()
