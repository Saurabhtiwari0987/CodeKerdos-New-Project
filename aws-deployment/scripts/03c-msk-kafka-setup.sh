#!/bin/bash
# ============================================================
# STEP 3C — Amazon MSK (Managed Kafka)
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — Amazon MSK (Kafka)"
echo "============================================="

# ── 3C.1 Create MSK Configuration ──────────────
echo ""
echo "=== 3C.1 Creating MSK Configuration ==="

cat > /tmp/msk-config.properties << 'EOF'
auto.create.topics.enable=true
log.retention.hours=168
num.partitions=3
default.replication.factor=2
min.insync.replicas=1
log.cleanup.policy=delete
message.max.bytes=10485760
EOF

MSK_CONFIG_ARN=$(aws kafka create-configuration \
  --name codekerdos-kafka-config \
  --description "CodeKerdos Kafka configuration" \
  --kafka-versions "3.5.1" \
  --server-properties fileb:///tmp/msk-config.properties \
  --query 'Arn' --output text)

echo "✅ MSK Config: $MSK_CONFIG_ARN"

# ── 3C.2 Create MSK Cluster ────────────────────
echo ""
echo "=== 3C.2 Creating MSK Cluster ==="
echo "⏳ This takes ~20-30 minutes..."

MSK_CLUSTER_ARN=$(aws kafka create-cluster \
  --cluster-name codekerdos-kafka \
  --kafka-version "3.5.1" \
  --number-of-broker-nodes 2 \
  --broker-node-group-info "{
    \"InstanceType\": \"kafka.t3.small\",
    \"ClientSubnets\": [\"$PRIVATE_SUBNET_1\", \"$PRIVATE_SUBNET_2\"],
    \"SecurityGroups\": [\"$DB_SG\"],
    \"StorageInfo\": {
      \"EbsStorageInfo\": { \"VolumeSize\": 20 }
    }
  }" \
  --configuration-info "{
    \"Arn\": \"$MSK_CONFIG_ARN\",
    \"Revision\": 1
  }" \
  --encryption-info "{
    \"EncryptionInTransit\": {
      \"ClientBroker\": \"TLS_PLAINTEXT\",
      \"InCluster\": true
    }
  }" \
  --tags Name=codekerdos-kafka,Project=codekerdos \
  --query 'ClusterArn' --output text)

echo "⏳ Waiting for MSK cluster (this is slow)..."
aws kafka wait cluster-active --cluster-arn $MSK_CLUSTER_ARN

# Get broker endpoints
MSK_BROKERS=$(aws kafka get-bootstrap-brokers \
  --cluster-arn $MSK_CLUSTER_ARN \
  --query 'BootstrapBrokerStringTls' \
  --output text)

echo "✅ MSK Kafka ready!"
echo "   Brokers: $MSK_BROKERS"

echo "export MSK_CLUSTER_ARN=$MSK_CLUSTER_ARN" >> ./resource-ids.sh
echo "export MSK_BROKERS=$MSK_BROKERS" >> ./resource-ids.sh

# ── 3C.3 Create required topics ────────────────
echo ""
echo "=== 3C.3 Topics are auto-created on first use ==="
echo "Required topics:"
echo "  - user.registered"
echo "  - order.created"
echo "  - order.cancelled"
echo "  - product.viewed"
echo ""
echo "=== Step 3C COMPLETE ==="
echo "  MSK Brokers: $MSK_BROKERS"
