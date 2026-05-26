#!/bin/bash
# ============================================================
# STEP 4 — EC2 Instances
# Creates: 1 Bastion (public) + 2 App servers (private)
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — EC2 Instances"
echo "============================================="

# ── 4.1 Create Key Pair ────────────────────────
echo ""
echo "=== 4.1 Creating Key Pair ==="
aws ec2 create-key-pair \
  --key-name $KEY_PAIR_NAME \
  --query 'KeyMaterial' \
  --output text > ~/.ssh/${KEY_PAIR_NAME}.pem

chmod 400 ~/.ssh/${KEY_PAIR_NAME}.pem
echo "✅ Key saved: ~/.ssh/${KEY_PAIR_NAME}.pem"

# ── 4.2 Get latest Amazon Linux 2023 AMI ───────
echo ""
echo "=== 4.2 Getting latest AMI ==="
AMI_ID=$(aws ec2 describe-images \
  --owners amazon \
  --filters \
    "Name=name,Values=al2023-ami-2023*-x86_64" \
    "Name=state,Values=available" \
  --query 'sort_by(Images, &CreationDate)[-1].ImageId' \
  --output text)
echo "✅ AMI: $AMI_ID"

# ── 4.3 Bastion Host (public subnet) ───────────
echo ""
echo "=== 4.3 Launching Bastion Host ==="

# Bastion SG — SSH only from your IP
BASTION_SG=$(aws ec2 create-security-group \
  --group-name codekerdos-bastion-sg \
  --description "Bastion host SSH access" \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text)

aws ec2 authorize-security-group-ingress \
  --group-id $BASTION_SG \
  --protocol tcp --port 22 --cidr YOUR_IP/32

aws ec2 create-tags --resources $BASTION_SG \
  --tags Key=Name,Value=codekerdos-bastion-sg

BASTION_ID=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type t3.micro \
  --key-name $KEY_PAIR_NAME \
  --subnet-id $PUBLIC_SUBNET_1 \
  --security-group-ids $BASTION_SG \
  --associate-public-ip-address \
  --tag-specifications \
    "ResourceType=instance,Tags=[{Key=Name,Value=codekerdos-bastion},{Key=Role,Value=bastion}]" \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "⏳ Waiting for bastion..."
aws ec2 wait instance-running --instance-ids $BASTION_ID

BASTION_IP=$(aws ec2 describe-instances \
  --instance-ids $BASTION_ID \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --output text)

echo "✅ Bastion: $BASTION_ID — IP: $BASTION_IP"

# ── 4.4 App Server User Data Script ────────────
echo ""
echo "=== 4.4 Preparing App Server User Data ==="

cat > /tmp/app-userdata.sh << 'USERDATA'
#!/bin/bash
set -e
exec > >(tee /var/log/userdata.log|logger -t userdata -s 2>/dev/console) 2>&1

echo "=== CodeKerdos App Server Bootstrap ==="

# Update system
dnf update -y
dnf install -y git curl wget

# Install Docker
dnf install -y docker
systemctl enable docker
systemctl start docker
usermod -aG docker ec2-user

# Install Docker Compose
curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" \
  -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

# Install Node.js 20
curl -fsSL https://rpm.nodesource.com/setup_20.x | bash -
dnf install -y nodejs

# Install CloudWatch agent
dnf install -y amazon-cloudwatch-agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config -m ec2 -s -c ssm:/codekerdos/cloudwatch-config

# Pull and run CodeKerdos services
mkdir -p /opt/codekerdos
cd /opt/codekerdos

# Clone repo (replace with your GitHub repo)
git clone https://github.com/YOUR_USERNAME/codekerdos.git .

# Create production .env files from SSM Parameter Store
aws ssm get-parameter --name /codekerdos/env/auth-service \
  --with-decryption --query 'Parameter.Value' --output text \
  > auth-service/.env

aws ssm get-parameter --name /codekerdos/env/user-service \
  --with-decryption --query 'Parameter.Value' --output text \
  > user-service/.env

aws ssm get-parameter --name /codekerdos/env/product-service \
  --with-decryption --query 'Parameter.Value' --output text \
  > product-service/.env

aws ssm get-parameter --name /codekerdos/env/order-service \
  --with-decryption --query 'Parameter.Value' --output text \
  > order-service/.env

aws ssm get-parameter --name /codekerdos/env/notification-service \
  --with-decryption --query 'Parameter.Value' --output text \
  > notification-service/.env

aws ssm get-parameter --name /codekerdos/env/recommendation-service \
  --with-decryption --query 'Parameter.Value' --output text \
  > recommendation-service/.env

aws ssm get-parameter --name /codekerdos/env/api-gateway \
  --with-decryption --query 'Parameter.Value' --output text \
  > api-gateway/.env

# Build and start all services
cd docker-compose
docker-compose up -d --build

echo "=== Bootstrap complete ==="
USERDATA

echo "✅ User data script prepared"

# ── 4.5 Launch App Server 1 (AZ-a) ─────────────
echo ""
echo "=== 4.5 Launching App Server 1 ==="

APP1_ID=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type t3.medium \
  --key-name $KEY_PAIR_NAME \
  --subnet-id $PRIVATE_SUBNET_1 \
  --security-group-ids $APP_SG \
  --iam-instance-profile Name=codekerdos-ec2-profile \
  --user-data file:///tmp/app-userdata.sh \
  --block-device-mappings \
    "[{\"DeviceName\":\"/dev/xvda\",\"Ebs\":{\"VolumeSize\":30,\"VolumeType\":\"gp3\",\"DeleteOnTermination\":true}}]" \
  --tag-specifications \
    "ResourceType=instance,Tags=[{Key=Name,Value=codekerdos-app-1},{Key=Role,Value=app-server}]" \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "⏳ Waiting for App Server 1..."
aws ec2 wait instance-running --instance-ids $APP1_ID

APP1_PRIVATE_IP=$(aws ec2 describe-instances \
  --instance-ids $APP1_ID \
  --query 'Reservations[0].Instances[0].PrivateIpAddress' \
  --output text)

echo "✅ App Server 1: $APP1_ID — Private IP: $APP1_PRIVATE_IP"

# ── 4.6 Launch App Server 2 (AZ-b) ─────────────
echo ""
echo "=== 4.6 Launching App Server 2 ==="

APP2_ID=$(aws ec2 run-instances \
  --image-id $AMI_ID \
  --instance-type t3.medium \
  --key-name $KEY_PAIR_NAME \
  --subnet-id $PRIVATE_SUBNET_2 \
  --security-group-ids $APP_SG \
  --iam-instance-profile Name=codekerdos-ec2-profile \
  --user-data file:///tmp/app-userdata.sh \
  --block-device-mappings \
    "[{\"DeviceName\":\"/dev/xvda\",\"Ebs\":{\"VolumeSize\":30,\"VolumeType\":\"gp3\",\"DeleteOnTermination\":true}}]" \
  --tag-specifications \
    "ResourceType=instance,Tags=[{Key=Name,Value=codekerdos-app-2},{Key=Role,Value=app-server}]" \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "⏳ Waiting for App Server 2..."
aws ec2 wait instance-running --instance-ids $APP2_ID

APP2_PRIVATE_IP=$(aws ec2 describe-instances \
  --instance-ids $APP2_ID \
  --query 'Reservations[0].Instances[0].PrivateIpAddress' \
  --output text)

echo "✅ App Server 2: $APP2_ID — Private IP: $APP2_PRIVATE_IP"

# Save IDs
echo "export BASTION_SG=$BASTION_SG" >> ./resource-ids.sh
echo "export BASTION_ID=$BASTION_ID" >> ./resource-ids.sh
echo "export BASTION_IP=$BASTION_IP" >> ./resource-ids.sh
echo "export APP1_ID=$APP1_ID" >> ./resource-ids.sh
echo "export APP1_PRIVATE_IP=$APP1_PRIVATE_IP" >> ./resource-ids.sh
echo "export APP2_ID=$APP2_ID" >> ./resource-ids.sh
echo "export APP2_PRIVATE_IP=$APP2_PRIVATE_IP" >> ./resource-ids.sh
echo "export AMI_ID=$AMI_ID" >> ./resource-ids.sh

echo ""
echo "=== Step 4 COMPLETE ==="
echo "  Bastion:      $BASTION_IP (public)"
echo "  App Server 1: $APP1_PRIVATE_IP (private)"
echo "  App Server 2: $APP2_PRIVATE_IP (private)"
echo ""
echo "SSH to bastion: ssh -i ~/.ssh/${KEY_PAIR_NAME}.pem ec2-user@$BASTION_IP"
echo "Then hop:       ssh -i ${KEY_PAIR_NAME}.pem ec2-user@$APP1_PRIVATE_IP"
