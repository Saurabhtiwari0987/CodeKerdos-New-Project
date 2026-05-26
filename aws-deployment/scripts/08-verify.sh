#!/bin/bash
# ============================================================
# STEP 8 — Verification & Smoke Tests
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — Deployment Verification"
echo "============================================="

BASE_URL="http://$ALB_DNS"

echo ""
echo "ALB URL: $BASE_URL"
echo ""

# ── Health checks ───────────────────────────────
echo "=== Service Health Checks ==="

check_health() {
  local name=$1
  local url=$2
  local status=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "$url")
  if [ "$status" = "200" ]; then
    echo "  ✅ $name — HTTP $status"
  else
    echo "  ❌ $name — HTTP $status (expected 200)"
  fi
}

check_health "Frontend"            "$BASE_URL/"
check_health "API Gateway"         "$BASE_URL/api/health"
check_health "Auth Service"        "$BASE_URL/api/auth/health"
check_health "User Service"        "$BASE_URL/api/users/health"
check_health "Product Service"     "$BASE_URL/api/products/health"
check_health "Order Service"       "$BASE_URL/api/orders/health"
check_health "Notification"        "$BASE_URL/api/notifications/health"
check_health "Recommendations"     "$BASE_URL/api/recommendations/health"

# ── Register a test user ────────────────────────
echo ""
echo "=== Smoke Test — Register + Login + Create Product ==="

echo "  → Registering test user..."
REG=$(curl -s -X POST "$BASE_URL/api/auth/register" \
  -H "Content-Type: application/json" \
  -d '{
    "email": "smoketest@codekerdos.dev",
    "password": "SmokeTest1!",
    "firstName": "Smoke",
    "lastName": "Test",
    "role": "user"
  }')

TOKEN=$(echo $REG | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['data']['accessToken'])" 2>/dev/null)

if [ -z "$TOKEN" ]; then
  echo "  ⚠️  Registration may have failed or user exists — trying login"
  LOGIN=$(curl -s -X POST "$BASE_URL/api/auth/login" \
    -H "Content-Type: application/json" \
    -d '{"email":"smoketest@codekerdos.dev","password":"SmokeTest1!"}')
  TOKEN=$(echo $LOGIN | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['data']['accessToken'])" 2>/dev/null)
fi

if [ -n "$TOKEN" ]; then
  echo "  ✅ Auth working — got token"
else
  echo "  ❌ Auth failed — check auth-service logs"
  exit 1
fi

# List products (no auth needed for read)
echo ""
echo "  → Listing products..."
PRODUCTS=$(curl -s "$BASE_URL/api/products" \
  -H "Authorization: Bearer $TOKEN")
echo "  ✅ Products endpoint: $(echo $PRODUCTS | python3 -c "import sys,json; d=json.load(sys.stdin); print('success=' + str(d.get('success', False)))" 2>/dev/null)"

# Recommendations
echo ""
echo "  → Getting recommendations..."
RECS=$(curl -s "$BASE_URL/api/recommendations" \
  -H "Authorization: Bearer $TOKEN")
echo "  ✅ Recommendations: $(echo $RECS | python3 -c "import sys,json; d=json.load(sys.stdin); print('success=' + str(d.get('success', False)))" 2>/dev/null)"

# ── Infrastructure summary ──────────────────────
echo ""
echo "============================================="
echo " DEPLOYMENT SUMMARY"
echo "============================================="
echo ""
echo "  🌐 Application URL:  http://$ALB_DNS"
echo "  🔐 VPC:              $VPC_ID"
echo "  🖥️  App Server 1:     $APP1_PRIVATE_IP (private)"
echo "  🖥️  App Server 2:     $APP2_PRIVATE_IP (private)"
echo "  🐉 Bastion:          $BASTION_IP (public)"
echo "  🗄️  RDS PostgreSQL:   $RDS_ENDPOINT"
echo "  📦 Redis:            $REDIS_ENDPOINT"
echo "  🍃 DocumentDB:       $DOCDB_ENDPOINT"
echo "  📨 MSK Kafka:        $MSK_BROKERS"
echo "  📊 CloudWatch:       /codekerdos/* log groups"
echo ""
echo "  SSH to Bastion:  ssh -i ~/.ssh/${KEY_PAIR_NAME}.pem ec2-user@$BASTION_IP"
echo "  Then to App:     ssh -i ${KEY_PAIR_NAME}.pem ec2-user@$APP1_PRIVATE_IP"
echo ""
echo "  Docker logs on EC2:"
echo "    docker logs api-gateway -f"
echo "    docker logs auth-service -f"
echo "    docker ps"
echo ""
echo "  CloudWatch logs:"
echo "    aws logs tail /codekerdos/system --follow"
echo ""
echo "============================================="
