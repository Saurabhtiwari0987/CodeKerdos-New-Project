#!/bin/bash
# ============================================================
# STEP 1 — IAM Setup
# Run this FIRST — creates deployment user + EC2 role
# ============================================================
source ./00-variables.sh

echo "=== 1.1 Create IAM deployment user ==="
aws iam create-user --user-name codekerdos-deploy

# Attach required policies (least privilege)
aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/AmazonEC2FullAccess

aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/AmazonRDSFullAccess

aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/AmazonElastiCacheFullAccess

aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/AmazonMSKFullAccess

aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/ElasticLoadBalancingFullAccess

aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/AmazonVPCFullAccess

aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/CloudWatchFullAccess

aws iam attach-user-policy \
  --user-name codekerdos-deploy \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess

echo "✅ IAM deploy user created"

# Create access keys for deployment user
echo "=== 1.2 Create access keys ==="
aws iam create-access-key --user-name codekerdos-deploy \
  --query 'AccessKey.[AccessKeyId,SecretAccessKey]' \
  --output table
echo "⚠️  SAVE THESE KEYS — they won't be shown again"

echo ""
echo "=== 1.3 Create EC2 Instance Role ==="
# Trust policy for EC2
cat > /tmp/ec2-trust-policy.json << 'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Service": "ec2.amazonaws.com" },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

aws iam create-role \
  --role-name codekerdos-ec2-role \
  --assume-role-policy-document file:///tmp/ec2-trust-policy.json \
  --description "Role for CodeKerdos EC2 instances"

# Attach policies to EC2 role
aws iam attach-role-policy \
  --role-name codekerdos-ec2-role \
  --policy-arn arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy

aws iam attach-role-policy \
  --role-name codekerdos-ec2-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore

aws iam attach-role-policy \
  --role-name codekerdos-ec2-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess

# Create instance profile
aws iam create-instance-profile \
  --instance-profile-name codekerdos-ec2-profile

aws iam add-role-to-instance-profile \
  --instance-profile-name codekerdos-ec2-profile \
  --role-name codekerdos-ec2-role

echo "✅ EC2 IAM role and instance profile created"

echo ""
echo "=== 1.4 Create S3 bucket for artifacts and logs ==="
aws s3api create-bucket \
  --bucket codekerdos-artifacts-$(date +%s) \
  --region $AWS_REGION \
  --create-bucket-configuration LocationConstraint=$AWS_REGION

aws s3api put-bucket-versioning \
  --bucket codekerdos-artifacts-$(date +%s) \
  --versioning-configuration Status=Enabled

echo "✅ S3 bucket created"
echo ""
echo "=== Step 1 COMPLETE ==="
