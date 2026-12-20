FROM python:3.11-slim

# Install Stockfish engine and system build dependencies
RUN apt-get update && apt-get install -y \
    stockfish \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy dependency specifications and install
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application source code
COPY . .

# Hugging Face Spaces default HTTP port is 7860
EXPOSE 7860

# Run Flask-SocketIO server with threaded Gunicorn worker (supports Stockfish subprocesses + WebSockets cleanly)
CMD ["gunicorn", "--worker-class", "gthread", "-w", "1", "--threads", "100", "--timeout", "120", "--bind", "0.0.0.0:7860", "app:app"]
