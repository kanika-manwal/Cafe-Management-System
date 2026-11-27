"""Download the official OpenCV Zoo YuNet and SFace ONNX models."""
from pathlib import Path
from urllib.request import urlretrieve

HERE = Path(__file__).resolve().parent / "models"
HERE.mkdir(parents=True, exist_ok=True)
FILES = {
    "face_detection_yunet_2023mar.onnx": "https://github.com/opencv/opencv_zoo/raw/refs/heads/main/models/face_detection_yunet/face_detection_yunet_2023mar.onnx",
    "face_recognition_sface_2021dec.onnx": "https://github.com/opencv/opencv_zoo/raw/refs/heads/main/models/face_recognition_sface/face_recognition_sface_2021dec.onnx",
}
for name, url in FILES.items():
    target = HERE / name
    if target.exists() and target.stat().st_size > 100_000:
        print(f"Already present: {name}")
        continue
    print(f"Downloading {name}...")
    temp = target.with_suffix(target.suffix + ".part")
    try:
        urlretrieve(url, temp)
        if temp.stat().st_size < 100_000:
            raise RuntimeError("Downloaded file is unexpectedly small; the model URL may have changed.")
        temp.replace(target)
        print(f"Saved {target}")
    finally:
        if temp.exists(): temp.unlink()
print("Face recognition models are ready.")
