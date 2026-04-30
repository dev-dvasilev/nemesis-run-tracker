#!/bin/bash
# Run on the Hetzner server to deploy / update Nemesis backend
# Usage: ./deploy.sh

set -e

echo "==> Pulling latest code..."
git pull origin main

echo "==> Building & restarting containers..."
docker compose pull db   # pull latest postgres image if any
docker compose up -d --build

echo "==> Waiting for API to be healthy..."
sleep 5
docker compose ps

echo "==> Done. API is live on port 8080"
