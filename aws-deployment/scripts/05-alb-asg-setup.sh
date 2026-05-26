#!/bin/bash
# ============================================================
# STEP 5 — Application Load Balancer + Auto Scaling Group
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — ALB + Auto Scaling Group"
echo "============================================="

# ── 5.1 Create ALB ─────────────────────────────
echo ""
echo "=== 5.1 Creating Application Load Balancer ==="
ALB_ARN=$(aws elbv2 create-load-balancer \
  --name codekerdos-alb \
  --subnets $PUBLIC_SUBNET_1 $PUBLIC_SUBNET_2 \
  --security-groups $ALB_SG \
  --scheme internet-facing \
  --type application \
  --ip-address-type ipv4 \
  --tags Key=Name,Value=codekerdos-alb \
         Key=Project,Value=codekerdos \
  --query 'LoadBalancers[0].LoadBalancerArn' \
  --output text)

ALB_DNS=$(aws elbv2 describe-load-balancers \
  --load-balancer-arns $ALB_ARN \
  --query 'LoadBalancers[0].DNSName' \
  --output text)

echo "✅ ALB created: $ALB_DNS"

# ── 5.2 Create Target Groups ────────────────────
echo ""
echo "=== 5.2 Creating Target Groups ==="

# Frontend TG (port 80)
FRONTEND_TG=$(aws elbv2 create-target-group \
  --name codekerdos-frontend-tg \
  --protocol HTTP --port 80 \
  --vpc-id $VPC_ID \
  --target-type instance \
  --health-check-path "/" \
  --health-check-interval-seconds 30 \
  --healthy-threshold-count 2 \
  --unhealthy-threshold-count 3 \
  --query 'TargetGroups[0].TargetGroupArn' \
  --output text)

# API Gateway TG (port 3000)
GATEWAY_TG=$(aws elbv2 create-target-group \
  --name codekerdos-gateway-tg \
  --protocol HTTP --port 3000 \
  --vpc-id $VPC_ID \
  --target-type instance \
  --health-check-path "/api/health" \
  --health-check-interval-seconds 30 \
  --healthy-threshold-count 2 \
  --unhealthy-threshold-count 3 \
  --query 'TargetGroups[0].TargetGroupArn' \
  --output text)

echo "✅ Target Groups:"
echo "   Frontend TG:     $FRONTEND_TG"
echo "   API Gateway TG:  $GATEWAY_TG"

# Register existing instances to target groups
aws elbv2 register-targets \
  --target-group-arn $FRONTEND_TG \
  --targets Id=$APP1_ID Id=$APP2_ID

aws elbv2 register-targets \
  --target-group-arn $GATEWAY_TG \
  --targets Id=$APP1_ID Id=$APP2_ID

echo "✅ Instances registered to target groups"

# ── 5.3 Create ALB Listeners ────────────────────
echo ""
echo "=== 5.3 Creating ALB Listeners ==="

# HTTP Listener — forward / to frontend, /api/* to gateway
HTTP_LISTENER=$(aws elbv2 create-listener \
  --load-balancer-arn $ALB_ARN \
  --protocol HTTP --port 80 \
  --default-actions Type=forward,TargetGroupArn=$FRONTEND_TG \
  --query 'Listeners[0].ListenerArn' \
  --output text)

# Add /api/* rule to route to API gateway target group
aws elbv2 create-rule \
  --listener-arn $HTTP_LISTENER \
  --priority 10 \
  --conditions '[{"Field":"path-pattern","Values":["/api/*"]}]' \
  --actions "[{\"Type\":\"forward\",\"TargetGroupArn\":\"$GATEWAY_TG\"}]"

echo "✅ Listeners created"
echo "   HTTP:80  / → Frontend"
echo "   HTTP:80  /api/* → API Gateway"

# ── 5.4 Launch Template for ASG ─────────────────
echo ""
echo "=== 5.4 Creating Launch Template for ASG ==="

cat > /tmp/launch-template.json << LTEOF
{
  "ImageId": "$AMI_ID",
  "InstanceType": "t3.medium",
  "KeyName": "$KEY_PAIR_NAME",
  "SecurityGroupIds": ["$APP_SG"],
  "IamInstanceProfile": {
    "Name": "codekerdos-ec2-profile"
  },
  "BlockDeviceMappings": [{
    "DeviceName": "/dev/xvda",
    "Ebs": {
      "VolumeSize": 30,
      "VolumeType": "gp3",
      "DeleteOnTermination": true,
      "Encrypted": true
    }
  }],
  "TagSpecifications": [{
    "ResourceType": "instance",
    "Tags": [
      {"Key": "Name", "Value": "codekerdos-asg-instance"},
      {"Key": "Project", "Value": "codekerdos"}
    ]
  }],
  "UserData": "$(base64 -w 0 /tmp/app-userdata.sh)"
}
LTEOF

LT_ID=$(aws ec2 create-launch-template \
  --launch-template-name codekerdos-lt \
  --version-description "CodeKerdos v1" \
  --launch-template-data file:///tmp/launch-template.json \
  --query 'LaunchTemplate.LaunchTemplateId' \
  --output text)

echo "✅ Launch Template: $LT_ID"

# ── 5.5 Auto Scaling Group ──────────────────────
echo ""
echo "=== 5.5 Creating Auto Scaling Group ==="

aws autoscaling create-auto-scaling-group \
  --auto-scaling-group-name codekerdos-asg \
  --launch-template LaunchTemplateId=$LT_ID,Version='$Latest' \
  --min-size 2 \
  --max-size 6 \
  --desired-capacity 2 \
  --vpc-zone-identifier "$PRIVATE_SUBNET_1,$PRIVATE_SUBNET_2" \
  --target-group-arns $FRONTEND_TG $GATEWAY_TG \
  --health-check-type ELB \
  --health-check-grace-period 300 \
  --tags Key=Name,Value=codekerdos-asg,PropagateAtLaunch=true \
         Key=Project,Value=codekerdos,PropagateAtLaunch=true

# Scale Up policy — CPU > 70%
SCALE_UP_POLICY=$(aws autoscaling put-scaling-policy \
  --auto-scaling-group-name codekerdos-asg \
  --policy-name codekerdos-scale-up \
  --policy-type TargetTrackingScaling \
  --target-tracking-configuration '{
    "PredefinedMetricSpecification": {
      "PredefinedMetricType": "ASGAverageCPUUtilization"
    },
    "TargetValue": 70.0,
    "ScaleInCooldown": 300,
    "ScaleOutCooldown": 60
  }' \
  --query 'PolicyARN' --output text)

echo "✅ ASG created with target tracking (CPU 70%)"

# Save ALB info
echo "export ALB_ARN=$ALB_ARN" >> ./resource-ids.sh
echo "export ALB_DNS=$ALB_DNS" >> ./resource-ids.sh
echo "export FRONTEND_TG=$FRONTEND_TG" >> ./resource-ids.sh
echo "export GATEWAY_TG=$GATEWAY_TG" >> ./resource-ids.sh
echo "export LT_ID=$LT_ID" >> ./resource-ids.sh

echo ""
echo "=== Step 5 COMPLETE ==="
echo ""
echo "  ALB DNS:  http://$ALB_DNS"
echo "  Routes:"
echo "    http://$ALB_DNS/         → Frontend (React)"
echo "    http://$ALB_DNS/api/*    → API Gateway"
echo ""
echo "  ASG: min=2, desired=2, max=6 (auto-scales at 70% CPU)"
