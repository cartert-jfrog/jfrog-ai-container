# JFrog AI Container — Self-Contained TinyLlama Image

A demo project that bakes a Hugging Face model (**TinyLlama-1.1B-Chat**) directly
into a Docker image. The model is downloaded **at build time** and stored in the
image layers, so the container runs fully offline at startup with no runtime model
download.

This illustrates "embedded" / "shadow" AI: the model becomes an immutable part of
the image artifact that can be scanned, signed, and tracked like any other
dependency.

## Project structure
- `Dockerfile` — trusts the corporate CA, installs Python deps, downloads the model at build time, and bakes it into `/app/model`.
- `requirements.txt` — pinned Python deps (`torch`, `transformers`, `safetensors`, `huggingface_hub`).
- `download_model.py` — pulls `TinyLlama/TinyLlama-1.1B-Chat-v1.0` into `/app/model` during the build.
- `app.py` — loads the baked-in model and runs a `text-generation` pipeline.
- `certs/zscaler-root-ca.crt` — the internal Zscaler root CA (see below). **Git-ignored; never committed.**
- `Dockerfile.cert.old` — reference copy of the CA-trust Dockerfile.
- `.gitignore` — keeps certificate material out of version control.

## Why the Zscaler certificate is added to the Dockerfile (the important part)
This network sits behind **Zscaler**, a TLS-inspecting proxy. Zscaler intercepts
outbound HTTPS and re-signs it on the fly with its own **`Zscaler Root CA`**. Your
host machine trusts that CA (it's installed in the macOS System keychain), so tools
on the host work without issue.

A Docker image does **not** inherit the host's trust store. The base
`python:3.10-slim` image only trusts the standard public CAs. So when a process
inside the container makes an HTTPS request, it is presented with a certificate
signed by an unknown ("Zscaler") issuer and **rejects it**.

That is exactly what broke the original build during `pip install`:
```
[SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed: unable to get local issuer certificate
Could not fetch URL https://pypi.org/simple/torch/ ... - skipping
ERROR: Could not find a version that satisfies the requirement torch==2.2.1
```
The same TLS failure also blocks the Hugging Face model download.

**The fix:** install the Zscaler root CA into the image's trust store so every
HTTPS client inside the container trusts the inspected traffic:
```dockerfile
COPY certs/zscaler-root-ca.crt /usr/local/share/ca-certificates/zscaler-root-ca.crt
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && update-ca-certificates \
    && rm -rf /var/lib/apt/lists/*

ENV PIP_CERT=/etc/ssl/certs/ca-certificates.crt \
    REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
```
- `update-ca-certificates` merges the CA into the system bundle at `/etc/ssl/certs/ca-certificates.crt`.
- The `ENV` variables point pip, `requests`, and `huggingface_hub`/`urllib` at that bundle, so **both** the PyPI install and the model download succeed through the proxy.

Without this, the only alternatives are disabling TLS verification (insecure) or
mirroring every dependency internally. Trusting the corporate CA is the clean,
secure fix.

## The certificate file
`certs/zscaler-root-ca.crt` is the **public** Zscaler root CA
(`CN=Zscaler Root CA, O=Zscaler Inc.`). It is not a secret, but it is
environment-specific, so it is kept out of git via `.gitignore`.

Regenerate it from the macOS System keychain when needed:
```bash
mkdir -p certs
security find-certificate -a -c "Zscaler Root CA" -p \
  /Library/Keychains/System.keychain > certs/zscaler-root-ca.crt
```
On a machine/network without Zscaler the file isn't needed for connectivity, but
the `COPY` step still expects it to exist — keep a local copy.

## Build & run
```bash
# Build: installs deps + downloads the model, baking it into the image
docker build -t local-ai-app:latest .

# Run: loads the embedded model and generates a sample response
docker run --rm local-ai-app:latest
```

## Notes
- The model (~2.2 GB) is embedded in the image layers, so the image is large but runs offline.
- This path installs directly from public PyPI through the trusted proxy; it does **not** route through JFrog Artifactory/Curation.
