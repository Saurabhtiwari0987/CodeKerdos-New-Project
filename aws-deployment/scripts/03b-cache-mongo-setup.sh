#!/bin/bash
# ============================================================
# STEP 3B — ElastiCache Redis + DocumentDB (MongoDB-compat)
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — ElastiCache Redis + MongoDB"
echo "============================================="

# ── 3B.1 ElastiCache Subnet Group ──────────────
echo ""
echo "=== 3B.1 Creating ElastiCache Subnet Group ==="
aws elasticache create-cache-subnet-group \
  --cache-subnet-group-name codekerdos-redis-subnet-group \
  --cache-subnet-group-description "CodeKerdos Redis subnet group" \
  --subnet-ids $PRIVATE_SUBNET_1 $PRIVATE_SUBNET_2

echo "✅ ElastiCache subnet group created"

# ── 3B.2 ElastiCache Redis Cluster ─────────────
echo ""
echo "=== 3B.2 Creating ElastiCache Redis Cluster ==="
echo "⏳ This takes ~5 minutes..."

aws elasticache create-cache-cluster \
  --cache-cluster-id codekerdos-redis \
  --cache-node-type cache.t3.micro \
  --engine redis \
  --engine-version "7.0" \
  --num-cache-nodes 1 \
  --cache-subnet-group-name codekerdos-redis-subnet-group \
  --security-group-ids $DB_SG \
  --port 6379 \
  --auto-minor-version-upgrade \
  --tags Key=Name,Value=codekerdos-redis \
         Key=Project,Value=codekerdos

echo "⏳ Waiting for Redis cluster..."
aws elasticache wait cache-cluster-available \
  --cache-cluster-id codekerdos-redis

REDIS_ENDPOINT=$(aws elasticache describe-cache-clusters \
  --cache-cluster-id codekerdos-redis \
  --show-cache-node-info \
  --query 'CacheClusters[0].CacheNodes[0].Endpoint.Address' \
  --output text)

echo "✅ Redis ready: $REDIS_ENDPOINT"
echo "export REDIS_ENDPOINT=$REDIS_ENDPOINT" >> ./resource-ids.sh

# ── 3B.3 DocumentDB (MongoDB-compatible) ───────
echo ""
echo "=== 3B.3 Creating DocumentDB Cluster ==="
echo "⏳ This takes ~10 minutes..."

# Subnet group
aws docdb create-db-subnet-group \
  --db-subnet-group-name codekerdos-docdb-subnet-group \
  --db-subnet-group-description "CodeKerdos DocumentDB subnet group" \
  --subnet-ids $PRIVATE_SUBNET_1 $PRIVATE_SUBNET_2

# DocumentDB cluster
aws docdb create-db-cluster \
  --db-cluster-identifier codekerdos-docdb \
  --engine docdb \
  --engine-version "5.0.0" \
  --master-username codekerdos_mongo \
  --master-user-password "CKm0ng0_2024Secure!" \
  --vpc-security-group-ids $DB_SG \
  --db-subnet-group-name codekerdos-docdb-subnet-group \
  --storage-encrypted \
  --backup-retention-period 7 \
  --deletion-protection \
  --tags Key=Name,Value=codekerdos-docdb \
         Key=Project,Value=codekerdos

# Add one instance to the cluster
aws docdb create-db-instance \
  --db-instance-identifier codekerdos-docdb-instance-1 \
  --db-cluster-identifier codekerdos-docdb \
  --db-instance-class db.t3.medium \
  --engine docdb

echo "⏳ Waiting for DocumentDB..."
aws docdb wait db-instance-available \
  --db-instance-identifier codekerdos-docdb-instance-1

DOCDB_ENDPOINT=$(aws docdb describe-db-clusters \
  --db-cluster-identifier codekerdos-docdb \
  --query 'DBClusters[0].Endpoint' \
  --output text)

echo "✅ DocumentDB ready: $DOCDB_ENDPOINT"
echo "export DOCDB_ENDPOINT=$DOCDB_ENDPOINT" >> ./resource-ids.sh

echo ""
echo "=== Step 3B COMPLETE ==="
echo "  Redis:     $REDIS_ENDPOINT:6379"
echo "  DocumentDB: $DOCDB_ENDPOINT:27017"
echo ""
echo "NOTE: DocumentDB requires TLS. Connection string:"
echo "  mongodb://codekerdos_mongo:CKm0ng0_2024Secure!@$DOCDB_ENDPOINT:27017/?tls=true&tlsCAFile=global-bundle.pem&replicaSet=rs0&readPreference=secondaryPreferred&retryWrites=false"
