# Use a standard Python base image
FROM python:3.10-slim

# Set working directory
WORKDIR /app

# Install the internal (Zscaler) root CA so all HTTPS traffic is trusted.
# This fixes both pip (PyPI) and the HuggingFace model download below, which
# are otherwise broken by the corporate TLS-inspecting proxy.
COPY certs/zscaler-root-ca.crt /usr/local/share/ca-certificates/zscaler-root-ca.crt
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && update-ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Point Python/pip/requests at the system CA bundle that now includes our CA.
ENV PIP_CERT=/etc/ssl/certs/ca-certificates.crt \
    REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt

# Copy requirements and install dependencies (direct from PyPI, trusted via the CA above)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application files
COPY download_model.py .
COPY app.py .

# Run the download script during the build process
# This bakes the model files (TinyLlama, ~2.2GB) into the Docker image layers
RUN python download_model.py

# Set the default command to run the application
CMD ["python", "app.py"]
