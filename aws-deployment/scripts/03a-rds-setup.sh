#!/bin/bash
# ============================================================
# STEP 3A — RDS PostgreSQL (Auth DB + User DB + Order DB)
# Deployed in private subnets
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — RDS PostgreSQL Setup"
echo "============================================="

# ── 3A.1 Create DB Subnet Group ────────────────
echo ""
echo "=== 3A.1 Creating DB Subnet Group ==="
aws rds create-db-subnet-group \
  --db-subnet-group-name codekerdos-db-subnet-group \
  --db-subnet-group-description "CodeKerdos private subnet group for RDS" \
  --subnet-ids $PRIVATE_SUBNET_1 $PRIVATE_SUBNET_2 \
  --tags Key=Name,Value=codekerdos-db-subnet-group

echo "✅ DB Subnet Group created"

# ── 3A.2 Create RDS Parameter Group ────────────
echo ""
echo "=== 3A.2 Creating RDS Parameter Group ==="
aws rds create-db-parameter-group \
  --db-parameter-group-name codekerdos-postgres16 \
  --db-parameter-group-family postgres16 \
  --description "CodeKerdos PostgreSQL 16 parameters"

# Tune for microservices workload
aws rds modify-db-parameter-group \
  --db-parameter-group-name codekerdos-postgres16 \
  --parameters \
    "ParameterName=max_connections,ParameterValue=200,ApplyMethod=pending-reboot" \
    "ParameterName=shared_buffers,ParameterValue={DBInstanceClassMemory/4},ApplyMethod=pending-reboot" \
    "ParameterName=log_statement,ParameterValue=ddl,ApplyMethod=immediate"

echo "✅ Parameter Group created"

# ── 3A.3 Create RDS Instance (single instance for cost savings) ──
echo ""
echo "=== 3A.3 Creating RDS PostgreSQL Instance ==="
echo "⏳ This takes ~10 minutes..."

aws rds create-db-instance \
  --db-instance-identifier codekerdos-postgres \
  --db-instance-class db.t3.micro \
  --engine postgres \
  --engine-version "16.1" \
  --master-username codekerdos_admin \
  --master-user-password "CK@dm1n2024Secure!" \
  --allocated-storage 20 \
  --max-allocated-storage 100 \
  --storage-type gp3 \
  --storage-encrypted \
  --db-subnet-group-name codekerdos-db-subnet-group \
  --vpc-security-group-ids $DB_SG \
  --db-parameter-group-name codekerdos-postgres16 \
  --backup-retention-period 7 \
  --preferred-backup-window "03:00-04:00" \
  --preferred-maintenance-window "Mon:04:00-Mon:05:00" \
  --no-publicly-accessible \
  --deletion-protection \
  --enable-cloudwatch-logs-exports '["postgresql","upgrade"]' \
  --tags Key=Name,Value=codekerdos-postgres \
         Key=Project,Value=codekerdos

echo "⏳ Waiting for RDS to be available..."
aws rds wait db-instance-available \
  --db-instance-identifier codekerdos-postgres

# Get RDS endpoint
RDS_ENDPOINT=$(aws rds describe-db-instances \
  --db-instance-identifier codekerdos-postgres \
  --query 'DBInstances[0].Endpoint.Address' \
  --output text)

echo "✅ RDS PostgreSQL ready: $RDS_ENDPOINT"

# ── 3A.4 Create the three databases ────────────
echo ""
echo "=== 3A.4 Creating databases inside RDS ==="
echo "Run these SQL commands after connecting to RDS from a bastion/EC2:"
cat << 'SQLEOF'
# Connect to RDS:
psql -h <RDS_ENDPOINT> -U codekerdos_admin -d postgres

# Then run:
CREATE DATABASE auth_db;
CREATE DATABASE user_db;
CREATE DATABASE order_db;

CREATE USER auth_user     WITH PASSWORD 'auth_pass_2024!';
CREATE USER user_user     WITH PASSWORD 'user_pass_2024!';
CREATE USER order_user    WITH PASSWORD 'order_pass_2024!';

GRANT ALL PRIVILEGES ON DATABASE auth_db  TO auth_user;
GRANT ALL PRIVILEGES ON DATABASE user_db  TO user_user;
GRANT ALL PRIVILEGES ON DATABASE order_db TO order_user;
SQLEOF

# Save RDS endpoint
echo "export RDS_ENDPOINT=$RDS_ENDPOINT" >> ./resource-ids.sh
echo "export RDS_MASTER_USER=codekerdos_admin" >> ./resource-ids.sh
echo "export RDS_MASTER_PASS='CK@dm1n2024Secure!'" >> ./resource-ids.sh

echo ""
echo "=== Step 3A COMPLETE ==="
echo "  RDS Endpoint: $RDS_ENDPOINT"
echo "  Port: 5432"
echo "  Master user: codekerdos_admin"
