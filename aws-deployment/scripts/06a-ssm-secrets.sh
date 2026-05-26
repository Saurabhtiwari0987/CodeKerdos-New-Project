#!/bin/bash
# ============================================================
# STEP 6A — SSM Parameter Store
# Stores all service env vars as SecureString
# EC2 instances pull these at boot via user data
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — SSM Parameter Store"
echo "============================================="

# Helper function
put_param() {
  local name=$1
  local value=$2
  aws ssm put-parameter \
    --name "$name" \
    --value "$value" \
    --type SecureString \
    --overwrite \
    --tags Key=Project,Value=codekerdos
  echo "  ✅ $name"
}

echo ""
echo "=== Storing API Gateway config ==="
put_param "/codekerdos/env/api-gateway" "
PORT=3000
NODE_ENV=production
JWT_SECRET=codekerdos_super_secret_jwt_key_change_in_prod
AUTH_SERVICE_URL=http://localhost:3001
USER_SERVICE_URL=http://localhost:3002
PRODUCT_SERVICE_URL=http://localhost:3003
ORDER_SERVICE_URL=http://localhost:3004
NOTIFICATION_SERVICE_URL=http://localhost:3005
RECOMMENDATION_SERVICE_URL=http://localhost:3006
RATE_LIMIT_WINDOW_MS=900000
RATE_LIMIT_MAX=100
"

echo ""
echo "=== Storing Auth Service config ==="
put_param "/codekerdos/env/auth-service" "
PORT=3001
NODE_ENV=production
JWT_SECRET=codekerdos_super_secret_jwt_key_change_in_prod
JWT_EXPIRES_IN=7d
JWT_REFRESH_EXPIRES_IN=30d
DB_HOST=$RDS_ENDPOINT
DB_PORT=5432
DB_NAME=auth_db
DB_USER=auth_user
DB_PASSWORD=auth_pass_2024!
KAFKA_BROKERS=$MSK_BROKERS
KAFKA_CLIENT_ID=auth-service
"

echo ""
echo "=== Storing User Service config ==="
put_param "/codekerdos/env/user-service" "
PORT=3002
NODE_ENV=production
DB_HOST=$RDS_ENDPOINT
DB_PORT=5432
DB_NAME=user_db
DB_USER=user_user
DB_PASSWORD=user_pass_2024!
"

echo ""
echo "=== Storing Product Service config ==="
put_param "/codekerdos/env/product-service" "
PORT=3003
NODE_ENV=production
MONGO_URI=mongodb://codekerdos_mongo:CKm0ng0_2024Secure!@${DOCDB_ENDPOINT}:27017/product_db?tls=true&tlsCAFile=/opt/codekerdos/global-bundle.pem&replicaSet=rs0&readPreference=secondaryPreferred&retryWrites=false
REDIS_HOST=$REDIS_ENDPOINT
REDIS_PORT=6379
REDIS_PASSWORD=
REDIS_TTL_PRODUCT=300
REDIS_TTL_LIST=60
KAFKA_BROKERS=$MSK_BROKERS
KAFKA_CLIENT_ID=product-service
"

echo ""
echo "=== Storing Order Service config ==="
put_param "/codekerdos/env/order-service" "
PORT=3004
NODE_ENV=production
DB_HOST=$RDS_ENDPOINT
DB_PORT=5432
DB_NAME=order_db
DB_USER=order_user
DB_PASSWORD=order_pass_2024!
KAFKA_BROKERS=$MSK_BROKERS
KAFKA_CLIENT_ID=order-service
PRODUCT_SERVICE_URL=http://localhost:3003
USER_SERVICE_URL=http://localhost:3002
"

echo ""
echo "=== Storing Notification Service config ==="
put_param "/codekerdos/env/notification-service" "
PORT=3005
NODE_ENV=production
KAFKA_BROKERS=$MSK_BROKERS
KAFKA_CLIENT_ID=notification-service
KAFKA_GROUP_ID=notification-group
EMAIL_FROM=noreply@codekerdos.dev
"

echo ""
echo "=== Storing Recommendation Service config ==="
put_param "/codekerdos/env/recommendation-service" "
PORT=3006
NODE_ENV=production
MONGO_URI=mongodb://codekerdos_mongo:CKm0ng0_2024Secure!@${DOCDB_ENDPOINT}:27017/recommendation_db?tls=true&tlsCAFile=/opt/codekerdos/global-bundle.pem&replicaSet=rs0&readPreference=secondaryPreferred&retryWrites=false
KAFKA_BROKERS=$MSK_BROKERS
KAFKA_CLIENT_ID=recommendation-service
KAFKA_GROUP_ID=recommendation-group
PRODUCT_SERVICE_URL=http://localhost:3003
"

echo ""
echo "=== Step 6A COMPLETE — All secrets stored in SSM ==="
echo "  View in console: AWS Systems Manager → Parameter Store"
echo "  Filter by: /codekerdos/*"
