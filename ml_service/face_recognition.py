"""Opt-in local face recognition. Stores a numeric template and a consented profile snapshot."""
import base64, json, os, time
import cv2
import numpy as np
from database import connection

BASE = os.path.dirname(__file__)
DETECTOR = os.path.join(BASE, "models", "face_detection_yunet_2023mar.onnx")
RECOGNIZER = os.path.join(BASE, "models", "face_recognition_sface_2021dec.onnx")

def engines():
    missing = [p for p in (DETECTOR, RECOGNIZER) if not os.path.isfile(p)]
    if missing:
        raise RuntimeError("OpenCV face model files are missing. Download the YuNet and SFace ONNX models into ml_service/models, then retry.")
    detector = cv2.FaceDetectorYN.create(DETECTOR, "", (320, 320), 0.80, 0.30, 5000)
    recognizer = cv2.FaceRecognizerSF.create(RECOGNIZER, "")
    return detector, recognizer

def capture_face():
    detector, recognizer = engines()
    cap = cv2.VideoCapture(0, cv2.CAP_DSHOW if os.name == "nt" else cv2.CAP_ANY)
    if not cap.isOpened():
        cap.release()
        raise RuntimeError("Webcam could not be opened. Allow camera access for desktop apps, close Teams/Zoom/Camera, then retry.")
    embedding = snapshot = None
    deadline = time.time() + 60
    try:
        while time.time() < deadline:
            ok, frame = cap.read()
            if not ok or frame is None:
                continue
            h, w = frame.shape[:2]
            detector.setInputSize((w, h))
            _, faces = detector.detect(frame)
            view = frame.copy()
            if faces is not None and len(faces):
                best = faces[int(np.argmax(faces[:, 14]))]
                x, y, bw, bh = best[:4].astype(int)
                cv2.rectangle(view, (x,y), (x+bw,y+bh), (30,190,90), 2)
                prompt = "Face detected - press SPACE to capture | ESC to cancel"
            else:
                prompt = "Move into frame and face camera | ESC to cancel"
            cv2.putText(view, prompt, (12, 30), cv2.FONT_HERSHEY_SIMPLEX, .58, (30,190,90), 2)
            cv2.imshow("CafeFlow Pro - Customer Face Capture", view)
            key = cv2.waitKey(1) & 0xFF
            if key == 27:
                raise RuntimeError("Face capture cancelled. You can use password sign-in instead.")
            if key == 32 and faces is not None and len(faces):
                face = faces[int(np.argmax(faces[:, 14]))]
                aligned = recognizer.alignCrop(frame, face)
                feature = recognizer.feature(aligned).flatten().astype(np.float32)
                norm = float(np.linalg.norm(feature))
                if norm < 1e-8:
                    continue
                embedding = (feature / norm).astype(float).tolist()
                # Store a small, cropped face snapshot only after explicit opt-in.
                x, y, bw, bh = face[:4].astype(int)
                pad = int(max(bw, bh) * .18)
                x1, y1 = max(0,x-pad), max(0,y-pad)
                x2, y2 = min(w,x+bw+pad), min(h,y+bh+pad)
                crop = frame[y1:y2, x1:x2]
                ok, jpg = cv2.imencode(".jpg", crop, [cv2.IMWRITE_JPEG_QUALITY, 88])
                if not ok:
                    raise RuntimeError("Could not create the face profile image. Try again.")
                snapshot = base64.b64encode(jpg.tobytes()).decode("ascii")
                break
        if embedding is None:
            raise RuntimeError("No face captured within 60 seconds. Check lighting, camera angle and try again.")
        return embedding, snapshot
    finally:
        cap.release()
        cv2.destroyAllWindows()

def register(customer_id: int):
    embedding, snapshot = capture_face()
    conn = connection()
    try:
        cur = conn.cursor()
        cur.execute("""INSERT INTO customer_face_templates
          (customer_id,embedding_json,consent_given,consent_at,active,profile_image_base64,last_recognized_at)
          VALUES(%s,%s,1,NOW(),1,%s,NULL)
          ON DUPLICATE KEY UPDATE embedding_json=VALUES(embedding_json),consent_given=1,
          consent_at=NOW(),active=1,profile_image_base64=VALUES(profile_image_base64),last_recognized_at=NULL""",
          (customer_id, json.dumps(embedding), snapshot))
        cur.execute("INSERT INTO face_recognition_events(customer_id,event_type,match_score) VALUES(%s,'REGISTERED',NULL)", (customer_id,))
        conn.commit()
    finally:
        conn.close()
    return {"status":"registered", "customer_id":customer_id, "message":"Face template and profile snapshot saved after consent. You can delete both from My Profile."}

def recognize():
    probe, _ = capture_face()
    conn = connection()
    try:
        cur = conn.cursor(dictionary=True)
        cur.execute("SELECT customer_id,embedding_json FROM customer_face_templates WHERE active=1 AND consent_given=1")
        rows = cur.fetchall()
    finally:
        conn.close()
    best_id, best_score = None, -1.0
    for row in rows:
        candidate = np.asarray(json.loads(row["embedding_json"]), dtype=float)
        score = float(np.dot(probe, candidate) / (np.linalg.norm(probe)*np.linalg.norm(candidate)+1e-12))
        if score > best_score:
            best_id, best_score = int(row["customer_id"]), score
    # OpenCV SFace cosine similarity threshold; tune only using a representative validation set.
    if best_id is None or best_score < 0.363:
        return {"status":"not_found", "similarity":round(best_score,4), "message":"No confident face match. Try better lighting or use password sign-in."}
    conn = connection()
    try:
        cur = conn.cursor(dictionary=True)
        cur.execute("SELECT customer_id,customer_name,phone,email FROM customers WHERE customer_id=%s", (best_id,))
        customer = cur.fetchone()
        if not customer:
            return {"status":"not_found", "message":"The matched customer record is unavailable."}
        cur.execute("UPDATE customer_face_templates SET last_recognized_at=NOW() WHERE customer_id=%s", (best_id,))
        cur.execute("INSERT INTO face_recognition_events(customer_id,event_type,match_score) VALUES(%s,'RECOGNIZED',%s)", (best_id,best_score))
        cur.execute("SELECT COUNT(*) visits,COALESCE(SUM(total_amount),0) total_spent,MAX(order_date) last_visit FROM orders WHERE customer_id=%s AND payment_status='PAID' AND order_status<>'CANCELLED'", (best_id,))
        history = cur.fetchone()
        cur.execute("SELECT m.item_name,SUM(oi.quantity) quantity FROM order_items oi JOIN orders o ON o.order_id=oi.order_id JOIN menu_items m ON m.item_id=oi.item_id WHERE o.customer_id=%s AND o.payment_status='PAID' GROUP BY m.item_name ORDER BY quantity DESC LIMIT 5", (best_id,))
        favorites = cur.fetchall()
        conn.commit()
    finally:
        conn.close()
    return {"status":"matched", "customer_id":best_id, "similarity":round(best_score,4), "customer":customer, "history":history, "favorite_items":favorites}

def revoke(customer_id: int):
    conn = connection()
    try:
        cur = conn.cursor()
        cur.execute("DELETE FROM customer_face_templates WHERE customer_id=%s", (customer_id,))
        cur.execute("INSERT INTO face_recognition_events(customer_id,event_type,match_score) VALUES(%s,'DELETED',NULL)", (customer_id,))
        conn.commit()
        return {"status":"deleted", "customer_id":customer_id, "deleted":cur.rowcount, "message":"Face template and profile snapshot deleted. Customer account and orders are unchanged."}
    finally:
        conn.close()
