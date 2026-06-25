from huggingface_hub import snapshot_download

model_id = "TinyLlama/TinyLlama-1.1B-Chat-v1.0"
save_path = "/app/model"

print(f"Downloading {model_id} (Approx. 2.2GB)...")
# Safely pull the model files directly to disk
snapshot_download(repo_id=model_id, local_dir=save_path)
print(f"Model files downloaded and saved to {save_path}")
