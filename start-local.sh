#!/bin/bash
# start-local.sh — Start full stack locally (WSL/Ubuntu)
set -e

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

echo "======================================"
echo "  CodeKerdos — Local Dev Stack"
echo "======================================"

# 1. Start infrastructure
echo ""
echo "▶ Starting infrastructure (Postgres, MongoDB, Redis, Kafka)..."
cd docker-compose
docker compose up -d postgres-auth postgres-user postgres-order mongodb redis zookeeper kafka kafka-ui

echo "⏳ Waiting 30s for Kafka to be ready..."
sleep 30

echo "✅ Infrastructure up"
docker compose ps --format "table {{.Name}}\t{{.Status}}\t{{.Ports}}"

cd "$ROOT"

# 2. Start microservices in background
echo ""
echo "▶ Starting microservices..."

SERVICES=(auth-service user-service product-service order-service notification-service recommendation-service api-gateway)
PIDS=()

for svc in "${SERVICES[@]}"; do
  echo "  → Starting $svc..."
  cd "$ROOT/$svc"
  npm run dev > "$ROOT/logs/$svc.log" 2>&1 &
  PIDS+=($!)
  sleep 1
done

mkdir -p "$ROOT/logs"

echo ""
echo "✅ All services started"
echo ""
echo "Service URLs:"
echo "  Frontend (Vite dev):  http://localhost:5173"
echo "  API Gateway:          http://localhost:3000"
echo "  Auth Service:         http://localhost:3001"
echo "  User Service:         http://localhost:3002"
echo "  Product Service:      http://localhost:3003"
echo "  Order Service:        http://localhost:3004"
echo "  Notification Service: http://localhost:3005"
echo "  Recommendation:       http://localhost:3006"
echo "  Kafka UI:             http://localhost:8080"
echo ""
echo "Logs at: $ROOT/logs/"
echo ""
echo "Press Ctrl+C to stop all services"

# Start frontend
cd "$ROOT/frontend"
npm run dev &
PIDS+=($!)

# Trap Ctrl+C — kill all background processes
trap 'echo ""; echo "Stopping all services..."; kill "${PIDS[@]}" 2>/dev/null; docker compose -f "$ROOT/docker-compose/docker-compose.yml" stop postgres-auth postgres-user postgres-order mongodb redis zookeeper kafka kafka-ui; exit 0' SIGINT

wait
