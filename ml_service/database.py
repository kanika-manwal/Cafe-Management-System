import os
import mysql.connector
import pandas as pd

def connection():
    return mysql.connector.connect(
        host=os.getenv("CAFE_DB_HOST", "127.0.0.1"),
        port=int(os.getenv("CAFE_DB_PORT", "3306")),
        database=os.getenv("CAFE_DB_NAME", "cafe_management_portal"),
        user=os.getenv("CAFE_DB_USER", "root"),
        password=os.getenv("CAFE_DB_PASSWORD", ""),
    )

def read_df(sql, params=None):
    conn = connection()
    try:
        return pd.read_sql(sql, conn, params=params)
    finally:
        conn.close()

def save_prediction(model_name, rows, result, metrics=None):
    import json
    conn = connection()
    try:
        cur = conn.cursor()
        cur.execute(
            "INSERT INTO ml_predictions(model_name,input_rows,result_json,metrics_json) VALUES(%s,%s,%s,%s)",
            (model_name, int(rows), json.dumps(result, default=str), json.dumps(metrics or {}, default=str))
        )
        conn.commit()
    finally:
        conn.close()
