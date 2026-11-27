from datetime import date, timedelta
from pathlib import Path
import joblib
import numpy as np
import pandas as pd
from sklearn.linear_model import LinearRegression
from sklearn.cluster import KMeans
from sklearn.ensemble import RandomForestRegressor, RandomForestClassifier, IsolationForest
from sklearn.metrics import mean_absolute_error, mean_squared_error, accuracy_score
from sklearn.preprocessing import StandardScaler
from mlxtend.frequent_patterns import apriori, association_rules
from database import read_df, save_prediction

MODEL_DIR = Path(__file__).resolve().parent / "models"
MODEL_DIR.mkdir(exist_ok=True)
def save_model(name, payload):
    joblib.dump(payload, MODEL_DIR / (name + ".joblib"))

def persist(name, rows, result, metrics=None):
    try: save_prediction(name, rows, result, metrics)
    except Exception as exc: result["persistence_warning"] = str(exc)
    return result

def forecast():
    df = read_df("""SELECT DATE(order_date) day, SUM(total_amount) revenue
                    FROM orders WHERE order_status='COMPLETED'
                    GROUP BY DATE(order_date) ORDER BY day""")
    if len(df) < 3:
        return {"model":"Linear Regression time-index forecast","status":"insufficient_data",
                "message":"At least 3 days with completed sales are needed.","rows":len(df)}
    df["day"] = pd.to_datetime(df["day"])
    df = df.set_index("day").asfreq("D").fillna(0).reset_index()
    df["t"] = np.arange(len(df))
    X, y = df[["t"]], df["revenue"].astype(float)
    model = LinearRegression().fit(X, y)
    save_model("sales_forecast", {"model": model, "feature": "sequential_day_index"})
    fitted = model.predict(X)
    future = pd.DataFrame({"t":np.arange(len(df),len(df)+7)})
    preds = np.maximum(0, model.predict(future))
    result = {"model":"Linear Regression time-index forecast","history_days":len(df),
              "forecast":[{"date":str(date.today()+timedelta(days=i+1)),"predicted_revenue":round(float(v),2)} for i,v in enumerate(preds)],
              "note":"Trend-only baseline; calendar effects and seasonality are not yet modelled."}
    metrics={"in_sample_mae":float(mean_absolute_error(y,fitted)),"in_sample_rmse":float(np.sqrt(mean_squared_error(y,fitted)))}
    return persist("sales_forecasting",len(df),result,metrics)

def segment():
    df=read_df("""SELECT c.customer_id,
        DATEDIFF(CURDATE(),MAX(o.order_date)) recency_days,
        COUNT(DISTINCT o.order_id) frequency,
        COALESCE(SUM(o.total_amount),0) monetary
        FROM customers c JOIN orders o ON o.customer_id=c.customer_id
        WHERE o.order_status='COMPLETED' GROUP BY c.customer_id""")
    if len(df)<3: return {"model":"K-Means","status":"insufficient_data","message":"Need at least 3 customers with completed orders.","rows":len(df)}
    X=np.log1p(df[["recency_days","frequency","monetary"]].astype(float))
    scaler=StandardScaler(); Z=scaler.fit_transform(X)
    k=min(3,len(df)); model=KMeans(n_clusters=k,random_state=42,n_init=10)
    df["cluster"]=model.fit_predict(Z)
    save_model("customer_kmeans", {"model": model, "scaler": scaler, "features": ["recency_days", "frequency", "monetary"]})
    result={"model":"K-Means RFM segmentation","customers":df[["customer_id","recency_days","frequency","monetary","cluster"]].to_dict("records"),
            "cluster_count":k,"features":["recency_days","frequency","monetary"]}
    return persist("customer_segmentation",len(df),result,{"inertia":float(model.inertia_)})

def association():
    rows=read_df("""SELECT oi.order_id, m.item_name FROM order_items oi
                    JOIN orders o ON o.order_id=oi.order_id
                    JOIN menu_items m ON m.item_id=oi.item_id
                    WHERE o.order_status='COMPLETED'""")
    if rows.empty or rows.order_id.nunique()<2:
        return {"model":"Apriori","status":"insufficient_data","message":"Need at least 2 completed orders containing items.","rows":int(rows.order_id.nunique()) if not rows.empty else 0}
    basket=rows.assign(present=1).pivot_table(index="order_id",columns="item_name",values="present",aggfunc="max",fill_value=0).astype(bool)
    frequent=apriori(basket,min_support=max(0.05,1/max(1,len(basket))),use_colnames=True)
    if frequent.empty: return {"model":"Apriori","rules":[],"message":"No frequent itemsets found at current support threshold."}
    rules=association_rules(frequent,metric="confidence",min_threshold=0.1)
    save_model("product_apriori", {"frequent_itemsets": frequent, "rules": rules})
    output=[]
    for _,r in rules.sort_values(["lift","confidence"],ascending=False).head(30).iterrows():
        output.append({"if_bought":list(r["antecedents"]),"then_also":list(r["consequents"]),
                       "support":round(float(r["support"]),4),"confidence":round(float(r["confidence"]),4),"lift":round(float(r["lift"]),4)})
    return persist("product_association",len(basket),{"model":"Apriori","transactions":len(basket),"rules":output})

def demand():
    df=read_df("""SELECT DATE(o.order_date) day, oi.item_id, m.item_name,
                    SUM(oi.quantity) quantity
                    FROM orders o JOIN order_items oi ON oi.order_id=o.order_id
                    JOIN menu_items m ON m.item_id=oi.item_id
                    WHERE o.order_status='COMPLETED'
                    GROUP BY DATE(o.order_date),oi.item_id,m.item_name ORDER BY day""")
    if len(df)<8: return {"model":"Random Forest Regressor","status":"insufficient_data","message":"Need at least 8 item-day observations for a basic demand model.","rows":len(df)}
    df["day"]=pd.to_datetime(df["day"]); df["dow"]=df.day.dt.dayofweek
    df["item_code"]=df.item_id.astype("category").cat.codes
    df["time_index"]=(df.day-df.day.min()).dt.days
    X=df[["item_code","dow","time_index"]]; y=df.quantity.astype(float)
    model=RandomForestRegressor(n_estimators=150,random_state=42,min_samples_leaf=1)
    model.fit(X,y)
    save_model("demand_random_forest", {"model": model, "item_codes": df[["item_id", "item_code"]].drop_duplicates().to_dict("records")})
    preds=model.predict(X)
    metrics={"training_mae":float(mean_absolute_error(y,preds)),"training_rmse":float(np.sqrt(mean_squared_error(y,preds)))}
    latest=df.groupby(["item_id","item_name"],as_index=False).tail(1)
    next_day=pd.Timestamp(date.today()+timedelta(days=1))
    out=[]
    for _,r in latest.iterrows():
        code=int(df.loc[df.item_id==r.item_id,"item_code"].iloc[0])
        x=pd.DataFrame([{"item_code":code,"dow":next_day.dayofweek,"time_index":int(r.time_index)+1}])
        out.append({"item":r.item_name,"predicted_quantity":round(max(0,float(model.predict(x)[0])),2)})
    return persist("demand_prediction",len(df),{"model":"Random Forest Regression","next_day":out},metrics)

def churn():
    df=read_df("""SELECT c.customer_id, DATEDIFF(CURDATE(),MAX(o.order_date)) recency_days,
                    COUNT(o.order_id) frequency, SUM(o.total_amount) monetary
                    FROM customers c JOIN orders o ON o.customer_id=c.customer_id
                    WHERE o.order_status='COMPLETED' GROUP BY c.customer_id""")
    if len(df)<8: return {"model":"Random Forest Classifier","status":"insufficient_data","message":"Need at least 8 customers with completed orders. Churn label is an inactivity proxy.","rows":len(df)}
    # Operational proxy label: inactive for >30 days. This is not observed cancellation intent.
    df["churn_proxy"]=(df.recency_days>30).astype(int)
    if df.churn_proxy.nunique()<2: return {"model":"Random Forest Classifier","status":"single_class","message":"Current customers do not contain both active and inactive proxy labels.","rows":len(df)}
    X=df[["recency_days","frequency","monetary"]].astype(float); y=df.churn_proxy
    model=RandomForestClassifier(n_estimators=150,random_state=42,class_weight="balanced")
    model.fit(X,y)
    save_model("customer_churn", {"model": model, "features": ["recency_days", "frequency", "monetary"]})
    probs=model.predict_proba(X)[:,list(model.classes_).index(1)]
    df["churn_probability"]=probs
    df["risk"]=pd.cut(probs,[-0.01,.35,.65,1.01],labels=["Low","Medium","High"]).astype(str)
    result={"model":"Random Forest classification","label_definition":"No completed order in the last 30 days (proxy label)",
            "customers":df[["customer_id","recency_days","frequency","monetary","churn_probability","risk"]].to_dict("records"),
            "warning":"This is an operational inactivity proxy, not verified customer churn intent."}
    return persist("customer_churn",len(df),result,{"training_accuracy_not_out_of_sample":float((model.predict(X)==y).mean())})

def anomalies():
    df=read_df("""SELECT DATE(order_date) day,SUM(total_amount) revenue,COUNT(*) orders_count
                  FROM orders WHERE order_status='COMPLETED' GROUP BY DATE(order_date) ORDER BY day""")
    if len(df)<8: return {"model":"Isolation Forest","status":"insufficient_data","message":"Need at least 8 days with completed orders.","rows":len(df)}
    X=df[["revenue","orders_count"]].astype(float)
    model=IsolationForest(contamination="auto",random_state=42)
    df["anomaly"]=model.fit_predict(X)
    save_model("sales_isolation_forest", {"model": model, "features": ["revenue", "orders_count"]})
    result={"model":"Isolation Forest","anomalies":df[df.anomaly==-1].to_dict("records"),
            "observations":len(df),"note":"Anomaly flags are prompts for human review, not evidence of fraud."}
    return persist("sales_anomaly_detection",len(df),result)


def main():
    import argparse, json, sys
    parser = argparse.ArgumentParser(description="Standalone Cafe ML runner")
    parser.add_argument("task", choices=["model", "face"])
    parser.add_argument("action")
    parser.add_argument("customer_id", nargs="?")
    args = parser.parse_args()
    try:
        if args.task == "model":
            actions = {
                "forecast": forecast, "segment": segment, "association": association,
                "demand": demand, "churn": churn, "anomalies": anomalies
            }
            if args.action not in actions:
                raise ValueError("Unknown model: " + args.action)
            result = actions[args.action]()
        else:
            from face_recognition import register, recognize, revoke
            if args.action == "recognize":
                result = recognize()
            elif args.action == "register":
                if not args.customer_id: raise ValueError("Customer ID is required.")
                result = register(int(args.customer_id))
            elif args.action == "revoke":
                if not args.customer_id: raise ValueError("Customer ID is required.")
                result = revoke(int(args.customer_id))
            else:
                raise ValueError("Unknown face action: " + args.action)
        print(json.dumps(result, default=str, ensure_ascii=False))
    except Exception as exc:
        print(json.dumps({"status":"error", "message":str(exc)}, ensure_ascii=False))
        sys.exit(1)

if __name__ == "__main__":
    main()
