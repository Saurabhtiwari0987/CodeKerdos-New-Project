#!/bin/bash
# ============================================================
# STEP 2 — VPC & Networking
# Creates: VPC, 2 Public + 2 Private subnets, IGW, NAT Gateway
#          Route Tables, Security Groups
# ============================================================
source ./00-variables.sh

echo "============================================="
echo " CodeKerdos — VPC & Networking Setup"
echo "============================================="

# ── 2.1 Create VPC ─────────────────────────────
echo ""
echo "=== 2.1 Creating VPC ==="
VPC_ID=$(aws ec2 create-vpc \
  --cidr-block 10.0.0.0/16 \
  --query 'Vpc.VpcId' \
  --output text)

aws ec2 modify-vpc-attribute \
  --vpc-id $VPC_ID \
  --enable-dns-hostnames

aws ec2 modify-vpc-attribute \
  --vpc-id $VPC_ID \
  --enable-dns-support

aws ec2 create-tags --resources $VPC_ID \
  --tags Key=Name,Value=codekerdos-vpc \
         Key=Project,Value=codekerdos \
         Key=Environment,Value=prod

echo "✅ VPC created: $VPC_ID"

# ── 2.2 Create Internet Gateway ────────────────
echo ""
echo "=== 2.2 Creating Internet Gateway ==="
IGW_ID=$(aws ec2 create-internet-gateway \
  --query 'InternetGateway.InternetGatewayId' \
  --output text)

aws ec2 attach-internet-gateway \
  --internet-gateway-id $IGW_ID \
  --vpc-id $VPC_ID

aws ec2 create-tags --resources $IGW_ID \
  --tags Key=Name,Value=codekerdos-igw

echo "✅ Internet Gateway: $IGW_ID"

# ── 2.3 Create Public Subnets ──────────────────
echo ""
echo "=== 2.3 Creating Public Subnets ==="

PUBLIC_SUBNET_1=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.1.0/24 \
  --availability-zone ${AWS_REGION}a \
  --query 'Subnet.SubnetId' \
  --output text)

aws ec2 modify-subnet-attribute \
  --subnet-id $PUBLIC_SUBNET_1 \
  --map-public-ip-on-launch

aws ec2 create-tags --resources $PUBLIC_SUBNET_1 \
  --tags Key=Name,Value=codekerdos-public-1a \
         Key=Type,Value=public

PUBLIC_SUBNET_2=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.2.0/24 \
  --availability-zone ${AWS_REGION}b \
  --query 'Subnet.SubnetId' \
  --output text)

aws ec2 modify-subnet-attribute \
  --subnet-id $PUBLIC_SUBNET_2 \
  --map-public-ip-on-launch

aws ec2 create-tags --resources $PUBLIC_SUBNET_2 \
  --tags Key=Name,Value=codekerdos-public-1b \
         Key=Type,Value=public

echo "✅ Public Subnets: $PUBLIC_SUBNET_1 | $PUBLIC_SUBNET_2"

# ── 2.4 Create Private Subnets ─────────────────
echo ""
echo "=== 2.4 Creating Private Subnets ==="

PRIVATE_SUBNET_1=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.10.0/24 \
  --availability-zone ${AWS_REGION}a \
  --query 'Subnet.SubnetId' \
  --output text)

aws ec2 create-tags --resources $PRIVATE_SUBNET_1 \
  --tags Key=Name,Value=codekerdos-private-1a \
         Key=Type,Value=private

PRIVATE_SUBNET_2=$(aws ec2 create-subnet \
  --vpc-id $VPC_ID \
  --cidr-block 10.0.11.0/24 \
  --availability-zone ${AWS_REGION}b \
  --query 'Subnet.SubnetId' \
  --output text)

aws ec2 create-tags --resources $PRIVATE_SUBNET_2 \
  --tags Key=Name,Value=codekerdos-private-1b \
         Key=Type,Value=private

echo "✅ Private Subnets: $PRIVATE_SUBNET_1 | $PRIVATE_SUBNET_2"

# ── 2.5 NAT Gateway (for private subnet outbound) ──
echo ""
echo "=== 2.5 Creating NAT Gateway ==="
# Allocate Elastic IP
EIP_ALLOC=$(aws ec2 allocate-address \
  --domain vpc \
  --query 'AllocationId' \
  --output text)

aws ec2 create-tags --resources $EIP_ALLOC \
  --tags Key=Name,Value=codekerdos-nat-eip

NAT_GW_ID=$(aws ec2 create-nat-gateway \
  --subnet-id $PUBLIC_SUBNET_1 \
  --allocation-id $EIP_ALLOC \
  --query 'NatGateway.NatGatewayId' \
  --output text)

aws ec2 create-tags --resources $NAT_GW_ID \
  --tags Key=Name,Value=codekerdos-nat-gw

echo "⏳ Waiting for NAT Gateway to become available..."
aws ec2 wait nat-gateway-available --nat-gateway-ids $NAT_GW_ID
echo "✅ NAT Gateway: $NAT_GW_ID"

# ── 2.6 Route Tables ───────────────────────────
echo ""
echo "=== 2.6 Creating Route Tables ==="

# Public Route Table
PUBLIC_RT=$(aws ec2 create-route-table \
  --vpc-id $VPC_ID \
  --query 'RouteTable.RouteTableId' \
  --output text)

aws ec2 create-tags --resources $PUBLIC_RT \
  --tags Key=Name,Value=codekerdos-public-rt

# Route: public subnets → Internet Gateway
aws ec2 create-route \
  --route-table-id $PUBLIC_RT \
  --destination-cidr-block 0.0.0.0/0 \
  --gateway-id $IGW_ID

# Associate public subnets
aws ec2 associate-route-table --route-table-id $PUBLIC_RT --subnet-id $PUBLIC_SUBNET_1
aws ec2 associate-route-table --route-table-id $PUBLIC_RT --subnet-id $PUBLIC_SUBNET_2

# Private Route Table
PRIVATE_RT=$(aws ec2 create-route-table \
  --vpc-id $VPC_ID \
  --query 'RouteTable.RouteTableId' \
  --output text)

aws ec2 create-tags --resources $PRIVATE_RT \
  --tags Key=Name,Value=codekerdos-private-rt

# Route: private subnets → NAT Gateway
aws ec2 create-route \
  --route-table-id $PRIVATE_RT \
  --destination-cidr-block 0.0.0.0/0 \
  --nat-gateway-id $NAT_GW_ID

# Associate private subnets
aws ec2 associate-route-table --route-table-id $PRIVATE_RT --subnet-id $PRIVATE_SUBNET_1
aws ec2 associate-route-table --route-table-id $PRIVATE_RT --subnet-id $PRIVATE_SUBNET_2

echo "✅ Route Tables configured"

# ── 2.7 Security Groups ────────────────────────
echo ""
echo "=== 2.7 Creating Security Groups ==="

# ALB Security Group — public facing
ALB_SG=$(aws ec2 create-security-group \
  --group-name codekerdos-alb-sg \
  --description "CodeKerdos ALB - public HTTP/HTTPS" \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text)

aws ec2 create-tags --resources $ALB_SG \
  --tags Key=Name,Value=codekerdos-alb-sg

aws ec2 authorize-security-group-ingress --group-id $ALB_SG \
  --protocol tcp --port 80   --cidr 0.0.0.0/0
aws ec2 authorize-security-group-ingress --group-id $ALB_SG \
  --protocol tcp --port 443  --cidr 0.0.0.0/0

echo "✅ ALB SG: $ALB_SG"

# App Server Security Group — private, only from ALB
APP_SG=$(aws ec2 create-security-group \
  --group-name codekerdos-app-sg \
  --description "CodeKerdos App Servers - from ALB only" \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text)

aws ec2 create-tags --resources $APP_SG \
  --tags Key=Name,Value=codekerdos-app-sg

# Allow traffic from ALB SG on all service ports
for PORT in 3000 3001 3002 3003 3004 3005 3006; do
  aws ec2 authorize-security-group-ingress --group-id $APP_SG \
    --protocol tcp --port $PORT --source-group $ALB_SG
done

# Allow internal service-to-service communication
aws ec2 authorize-security-group-ingress --group-id $APP_SG \
  --protocol tcp --port 0-65535 --source-group $APP_SG

# Allow SSH from your IP only (replace with your IP)
aws ec2 authorize-security-group-ingress --group-id $APP_SG \
  --protocol tcp --port 22 --cidr YOUR_IP/32

echo "✅ App SG: $APP_SG"

# Database Security Group — private, only from App SG
DB_SG=$(aws ec2 create-security-group \
  --group-name codekerdos-db-sg \
  --description "CodeKerdos Databases - from App SG only" \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text)

aws ec2 create-tags --resources $DB_SG \
  --tags Key=Name,Value=codekerdos-db-sg

# PostgreSQL
aws ec2 authorize-security-group-ingress --group-id $DB_SG \
  --protocol tcp --port 5432 --source-group $APP_SG
# MongoDB
aws ec2 authorize-security-group-ingress --group-id $DB_SG \
  --protocol tcp --port 27017 --source-group $APP_SG
# Redis
aws ec2 authorize-security-group-ingress --group-id $DB_SG \
  --protocol tcp --port 6379 --source-group $APP_SG
# Kafka
aws ec2 authorize-security-group-ingress --group-id $DB_SG \
  --protocol tcp --port 9092 --source-group $APP_SG

echo "✅ DB SG: $DB_SG"

# ── 2.8 Save all IDs to file ───────────────────
echo ""
echo "=== 2.8 Saving resource IDs ==="
cat > ./resource-ids.sh << EOF
#!/bin/bash
# Auto-generated by 02-vpc-setup.sh — $(date)
export VPC_ID=$VPC_ID
export IGW_ID=$IGW_ID
export PUBLIC_SUBNET_1=$PUBLIC_SUBNET_1
export PUBLIC_SUBNET_2=$PUBLIC_SUBNET_2
export PRIVATE_SUBNET_1=$PRIVATE_SUBNET_1
export PRIVATE_SUBNET_2=$PRIVATE_SUBNET_2
export NAT_GW_ID=$NAT_GW_ID
export PUBLIC_RT=$PUBLIC_RT
export PRIVATE_RT=$PRIVATE_RT
export ALB_SG=$ALB_SG
export APP_SG=$APP_SG
export DB_SG=$DB_SG
EOF

echo "✅ IDs saved to resource-ids.sh"
echo ""
echo "=== Step 2 COMPLETE — VPC Architecture ==="
echo ""
echo "  VPC:             $VPC_ID  (10.0.0.0/16)"
echo "  Public  Subnet 1: $PUBLIC_SUBNET_1  (10.0.1.0/24)  AZ-a"
echo "  Public  Subnet 2: $PUBLIC_SUBNET_2  (10.0.2.0/24)  AZ-b"
echo "  Private Subnet 1: $PRIVATE_SUBNET_1 (10.0.10.0/24) AZ-a"
echo "  Private Subnet 2: $PRIVATE_SUBNET_2 (10.0.11.0/24) AZ-b"
echo "  IGW:             $IGW_ID"
echo "  NAT GW:          $NAT_GW_ID"
echo "  ALB SG:          $ALB_SG"
echo "  App SG:          $APP_SG"
echo "  DB  SG:          $DB_SG"
