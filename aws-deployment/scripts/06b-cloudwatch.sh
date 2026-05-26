#!/bin/bash
# ============================================================
# STEP 6B — CloudWatch Monitoring + Alarms
# ============================================================
source ./00-variables.sh
source ./resource-ids.sh

echo "============================================="
echo " CodeKerdos — CloudWatch Setup"
echo "============================================="

# ── 6B.1 Create Log Groups ──────────────────────
echo ""
echo "=== 6B.1 Creating CloudWatch Log Groups ==="

SERVICES=(api-gateway auth-service user-service product-service order-service notification-service recommendation-service)

for svc in "${SERVICES[@]}"; do
  aws logs create-log-group \
    --log-group-name /codekerdos/$svc \
    --tags Project=codekerdos

  aws logs put-retention-policy \
    --log-group-name /codekerdos/$svc \
    --retention-in-days 14

  echo "  ✅ /codekerdos/$svc (14 day retention)"
done

# System logs
aws logs create-log-group --log-group-name /codekerdos/system
aws logs put-retention-policy --log-group-name /codekerdos/system --retention-in-days 30
echo "  ✅ /codekerdos/system (30 day retention)"

# ── 6B.2 CloudWatch Agent Config ────────────────
echo ""
echo "=== 6B.2 Storing CloudWatch Agent Config in SSM ==="

cat > /tmp/cw-agent-config.json << 'CWEOF'
{
  "agent": {
    "metrics_collection_interval": 60,
    "logfile": "/opt/aws/amazon-cloudwatch-agent/logs/amazon-cloudwatch-agent.log"
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/messages",
            "log_group_name": "/codekerdos/system",
            "log_stream_name": "{instance_id}/messages"
          },
          {
            "file_path": "/var/log/userdata.log",
            "log_group_name": "/codekerdos/system",
            "log_stream_name": "{instance_id}/userdata"
          },
          {
            "file_path": "/var/lib/docker/containers/**/*-json.log",
            "log_group_name": "/codekerdos/docker",
            "log_stream_name": "{instance_id}/docker",
            "multi_line_start_pattern": "^{"
          }
        ]
      }
    }
  },
  "metrics": {
    "namespace": "CodeKerdos",
    "metrics_collected": {
      "cpu": {
        "measurement": ["cpu_usage_idle", "cpu_usage_user", "cpu_usage_system"],
        "metrics_collection_interval": 60
      },
      "mem": {
        "measurement": ["mem_used_percent"],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": ["disk_used_percent"],
        "resources": ["/"],
        "metrics_collection_interval": 60
      },
      "net": {
        "measurement": ["net_bytes_recv", "net_bytes_sent"]
      }
    }
  }
}
CWEOF

aws ssm put-parameter \
  --name /codekerdos/cloudwatch-config \
  --value file:///tmp/cw-agent-config.json \
  --type String \
  --overwrite

echo "  ✅ CW Agent config stored"

# ── 6B.3 CloudWatch Alarms ──────────────────────
echo ""
echo "=== 6B.3 Creating CloudWatch Alarms ==="

# SNS topic for alerts
SNS_TOPIC=$(aws sns create-topic \
  --name codekerdos-alerts \
  --query 'TopicArn' --output text)

# Subscribe your email (replace with yours)
aws sns subscribe \
  --topic-arn $SNS_TOPIC \
  --protocol email \
  --notification-endpoint your@email.com

echo "  ✅ SNS topic: $SNS_TOPIC"
echo "  ⚠️  Check your email and confirm the subscription"

# High CPU alarm
aws cloudwatch put-metric-alarm \
  --alarm-name codekerdos-high-cpu \
  --alarm-description "CodeKerdos EC2 CPU > 80%" \
  --metric-name CPUUtilization \
  --namespace AWS/EC2 \
  --statistic Average \
  --period 300 \
  --threshold 80 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 2 \
  --alarm-actions $SNS_TOPIC \
  --dimensions Name=AutoScalingGroupName,Value=codekerdos-asg

echo "  ✅ CPU alarm (>80% for 10min)"

# ALB 5xx errors alarm
aws cloudwatch put-metric-alarm \
  --alarm-name codekerdos-alb-5xx \
  --alarm-description "CodeKerdos ALB 5xx errors > 10" \
  --metric-name HTTPCode_ELB_5XX_Count \
  --namespace AWS/ApplicationELB \
  --statistic Sum \
  --period 300 \
  --threshold 10 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 1 \
  --alarm-actions $SNS_TOPIC \
  --dimensions Name=LoadBalancer,Value=$(echo $ALB_ARN | cut -d: -f6)

echo "  ✅ ALB 5xx alarm (>10 errors in 5min)"

# RDS CPU alarm
aws cloudwatch put-metric-alarm \
  --alarm-name codekerdos-rds-cpu \
  --alarm-description "CodeKerdos RDS CPU > 75%" \
  --metric-name CPUUtilization \
  --namespace AWS/RDS \
  --statistic Average \
  --period 300 \
  --threshold 75 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 2 \
  --alarm-actions $SNS_TOPIC \
  --dimensions Name=DBInstanceIdentifier,Value=codekerdos-postgres

echo "  ✅ RDS CPU alarm"

# RDS Storage alarm
aws cloudwatch put-metric-alarm \
  --alarm-name codekerdos-rds-storage \
  --alarm-description "CodeKerdos RDS free storage < 5GB" \
  --metric-name FreeStorageSpace \
  --namespace AWS/RDS \
  --statistic Average \
  --period 300 \
  --threshold 5368709120 \
  --comparison-operator LessThanThreshold \
  --evaluation-periods 1 \
  --alarm-actions $SNS_TOPIC \
  --dimensions Name=DBInstanceIdentifier,Value=codekerdos-postgres

echo "  ✅ RDS storage alarm"

echo "export SNS_TOPIC=$SNS_TOPIC" >> ./resource-ids.sh

echo ""
echo "=== Step 6B COMPLETE ==="
echo "  Log groups: /codekerdos/* in CloudWatch"
echo "  Alarms: High CPU, ALB 5xx, RDS CPU, RDS Storage"
echo "  Dashboard: Create at https://$AWS_REGION.console.aws.amazon.com/cloudwatch"
