FROM alpine:latest

# Install dependencies needed for PocketBase
RUN apk add --no-cache ca-certificates unzip wget

# Download PocketBase (v0.22.6)
ARG PB_VERSION=0.22.6
RUN wget https://github.com/pocketbase/pocketbase/releases/download/v${PB_VERSION}/pocketbase_${PB_VERSION}_linux_amd64.zip \
    && unzip pocketbase_${PB_VERSION}_linux_amd64.zip \
    && rm pocketbase_${PB_VERSION}_linux_amd64.zip

# Create a data directory for persistent storage on Hugging Face Spaces
RUN mkdir -p /data

EXPOSE 7860

# Start PocketBase listening on 0.0.0.0:7860 with persistent data directory /data
CMD ["./pocketbase", "serve", "--http=0.0.0.0:7860", "--dir=/data"]
