# CodeKerdos — Cloud Native Microservices Platform

> Production-grade DevOps & Cloud learning platform — 7 microservices, event-driven architecture, full AWS deployment, Kubernetes, Terraform IaC, CI/CD, Prometheus monitoring, and ELK logging.

---

## Table of Contents

1. [Architecture](#1-architecture)
2. [Tech Stack](#2-tech-stack)
3. [Microservices](#3-microservices)
4. [Database Design](#4-database-design)
5. [Kafka Event Flow](#5-kafka-event-flow)
6. [Redis Caching Strategy](#6-redis-caching-strategy)
7. [Port Reference](#7-port-reference)
8. [Phase 2 — Local Development](#8-phase-2--local-development-setup)
9. [Phase 3 — Run on WSL Ubuntu](#9-phase-3--run-on-wsl-ubuntu)
10. [Phase 4 — Dockerize](#10-phase-4--dockerize-all-services)
11. [Phase 5 — Docker Compose](#11-phase-5--docker-compose-full-stack)
12. [Phase 6 — AWS Manual Deployment](#12-phase-6--aws-manual-deployment)
13. [Phase 7 — Terraform IaC](#13-phase-7--terraform-infrastructure-as-code)
14. [Phase 8 — Kubernetes EKS](#14-phase-8--kubernetes-on-eks)
15. [Phase 9 — CI/CD Pipelines](#15-phase-9--cicd-pipelines)
16. [Phase 10 — Monitoring & Logging](#16-phase-10--monitoring--logging)
17. [API Reference](#17-api-reference)
18. [Security](#18-security)
19. [Project Structure](#19-project-structure)
20. [Troubleshooting](#20-troubleshooting)

---

## 1. Architecture

```
                         ┌─────────────────┐
                         │   CodeKerdos UI  │
                         │  React + Vite    │
                         └────────┬────────┘
                                  │ HTTPS
                    ┌─────────────▼──────────────┐
                    │   Application Load Balancer │
                    │   / → Frontend              │
                    │   /api/* → API Gateway      │
                    └─────────────┬──────────────┘
                                  │
                    ┌─────────────▼──────────────┐
                    │        API Gateway          │
                    │  JWT Validation · Rate Limit│
                    │  Request Routing · Helmet   │
                    └──┬──┬──┬──┬──┬──────────────┘
                       │  │  │  │  │
          ┌────────────┘  │  │  │  └──────────────────┐
          ▼               ▼  │  ▼                     ▼
    ┌──────────┐   ┌──────┐  │ ┌───────┐  ┌──────────────┐
    │   Auth   │   │ User │  │ │Product│  │Recommendation│
    │  :3001   │   │:3002 │  │ │ :3003 │  │    :3006     │
    └────┬─────┘   └──┬───┘  │ └───┬───┘  └──────┬───────┘
         │            │      │     │              │
         ▼            ▼      │     ▼              │
       PG(auth)    PG(user)  │  Mongo + Redis     │
                             │         │          │
                             │   ┌─────▼──┐       │
                             │   │ Order  │       │
                             │   │ :3004  │       │
                             │   └───┬────┘       │
                             │       │            │
                             └── Kafka ───────────┘
                                     │
                              ┌──────▼─────────┐
                              │ Notification   │
                              │    :3005       │
                              │ Kafka Consumer │
                              │ Email Sim      │
                              └────────────────┘
```

### AWS Cloud Architecture

```
Region: ap-south-1 (Mumbai)
┌──────────────────────────── VPC 10.0.0.0/16 ─────────────────────────────┐
│  ┌────── Public Subnet AZ-a ──────┐  ┌────── Public Subnet AZ-b ─────┐  │
│  │  10.0.1.0/24                   │  │  10.0.2.0/24                  │  │
│  │  [Bastion]  [ALB Node]         │  │  [NAT GW]   [ALB Node]        │  │
│  └────────────────────────────────┘  └───────────────────────────────┘  │
│  ┌────── Private Subnet AZ-a ─────┐  ┌────── Private Subnet AZ-b ─────┐ │
│  │  10.0.10.0/24                  │  │  10.0.11.0/24                  │ │
│  │  [EKS Node / App Server 1]     │  │  [EKS Node / App Server 2]     │ │
│  │  [RDS PostgreSQL Primary]      │  │  [RDS Standby]                 │ │
│  │  [ElastiCache Redis]           │  │  [DocumentDB Instance]         │ │
│  │  [MSK Kafka Broker 1]          │  │  [MSK Kafka Broker 2]          │ │
│  └────────────────────────────────┘  └────────────────────────────────┘ │
└────────────────────────────────────────────────────────────────────────────┘
Internet → Route53 → ALB → EKS Ingress → Services → RDS/Redis/MSK/DocDB
```

---

## 2. Tech Stack

| Layer            | Technology                                | Version  |
|------------------|-------------------------------------------|----------|
| Backend          | Node.js + Express                         | 20 LTS   |
| Frontend         | React + Vite + React Router               | 18 / 5   |
| Auth             | JWT + bcrypt + Refresh Tokens             | —        |
| ORM              | Sequelize (PostgreSQL) + Mongoose (Mongo) | 6 / 8    |
| Cache            | Redis (node-redis)                        | 7        |
| Message Broker   | Apache Kafka (KafkaJS)                    | 3.5      |
| Container        | Docker + Docker Compose                   | 24 / 2.x |
| Orchestration    | Kubernetes (Amazon EKS)                   | 1.28     |
| Cloud            | AWS (ap-south-1 Mumbai)                   | —        |
| IaC              | Terraform                                 | 1.6+     |
| CI/CD            | GitHub Actions + Jenkins                  | —        |
| Monitoring       | Prometheus + Grafana + Alertmanager       | —        |
| Logging          | Elasticsearch + Logstash + Kibana + Filebeat | 8.11  |
| Reverse Proxy    | Nginx (Frontend container)                | alpine   |
| Secret Mgmt      | AWS SSM Parameter Store (SecureString)    | —        |

---

## 3. Microservices

| Service                 | Port | Database           | Publishes                          | Consumes                                              |
|-------------------------|------|--------------------|------------------------------------|-------------------------------------------------------|
| **API Gateway**         | 3000 | —                  | —                                  | —                                                     |
| **Auth Service**        | 3001 | PostgreSQL (auth)  | `user.registered`                 | —                                                     |
| **User Service**        | 3002 | PostgreSQL (user)  | —                                  | —                                                     |
| **Product Service**     | 3003 | MongoDB + Redis    | `product.viewed`                  | —                                                     |
| **Order Service**       | 3004 | PostgreSQL (order) | `order.created`, `order.cancelled`| —                                                     |
| **Notification Service**| 3005 | —                  | —                                  | `user.registered`, `order.created`, `order.cancelled` |
| **Recommendation Svc**  | 3006 | MongoDB            | —                                  | `user.registered`, `order.created`, `product.viewed`  |

---

## 4. Database Design

```sql
-- PostgreSQL: auth_db
users: id(uuid) | email | password_hash | role(user/admin/instructor)
       is_active | first_name | last_name | last_login_at | refresh_token

-- PostgreSQL: user_db
user_profiles: id | user_id | email | first_name | last_name | bio
               avatar_url | phone_number | country | timezone
               preferences(jsonb) | total_orders | total_spent

-- PostgreSQL: order_db
orders: id | user_id | status(pending/confirmed/completed/cancelled/refunded)
        total_amount | currency | payment_status
order_items: id | order_id | product_id | product_title | quantity
             unit_price | total_price
```

```javascript
// MongoDB: product_db
{ _id, title, description, price, category, tags[], mediaUrl,
  instructorId, isActive, stock(-1=unlimited), reviews[], avgRating, totalSales }

// MongoDB: recommendation_db
{ userId, productId, action(view/purchase/like/cart/search),
  weight(view=1/purchase=10/like=3), category, tags[], timestamps }
```

---

## 5. Kafka Event Flow

```
Topic               Producer    Consumers
────────────────────────────────────────────────────────────
user.registered  →  Auth     →  Notification, Recommendation
order.created    →  Order    →  Notification, Recommendation
order.cancelled  →  Order    →  Notification
product.viewed   →  Product  →  Recommendation

Consumer Groups:
  notification-group    (Notification Service)
  recommendation-group  (Recommendation Service)
```

---

## 6. Redis Caching Strategy

```
Key Pattern                  TTL     Invalidated By
────────────────────────────────────────────────────────────
product:{id}                 300s    PUT/DELETE /:id
product:list:{query_hash}     60s    POST/PUT/DELETE any product
session:{userId}            3600s    Logout
recommendations:{userId}     120s    New interaction recorded

Cache Flow: Request → Redis GET → HIT(~1ms) | MISS → MongoDB → Redis SET → Return
```

---

## 7. Port Reference

| Service                | Local | Docker | AWS             |
|------------------------|-------|--------|-----------------|
| Frontend               | 5173  | 80     | ALB:80/443      |
| API Gateway            | 3000  | 3000   | Internal:3000   |
| Auth Service           | 3001  | 3001   | Internal:3001   |
| User Service           | 3002  | 3002   | Internal:3002   |
| Product Service        | 3003  | 3003   | Internal:3003   |
| Order Service          | 3004  | 3004   | Internal:3004   |
| Notification Service   | 3005  | 3005   | Internal:3005   |
| Recommendation Service | 3006  | 3006   | Internal:3006   |
| PostgreSQL (auth)      | 5432  | 5432   | RDS:5432        |
| PostgreSQL (user)      | 5433  | 5433   | RDS:5432        |
| PostgreSQL (order)     | 5434  | 5434   | RDS:5432        |
| MongoDB                | 27017 | 27017  | DocDB:27017     |
| Redis                  | 6379  | 6379   | ElastiCache:6379|
| Kafka                  | 29092 | 29092  | MSK:9092        |
| Kafka UI               | 8080  | 8080   | —               |
| Prometheus             | 9090  | 9090   | Internal        |
| Grafana                | 3030  | 3030   | Internal        |
| Alertmanager           | 9093  | 9093   | Internal        |
| Elasticsearch          | 9200  | 9200   | Internal        |
| Kibana                 | 5601  | 5601   | Internal        |

---

## 8. Phase 2 — Local Development Setup

### Prerequisites

```bash
# Node.js 20
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt-get install -y nodejs
node --version   # v20.x.x

# Docker
sudo apt-get install -y docker.io docker-compose-plugin
sudo usermod -aG docker $USER && newgrp docker
```

### Install & configure

```bash
git clone https://github.com/YOUR_USERNAME/codekerdos.git
cd codekerdos

# Install all deps
for svc in api-gateway auth-service user-service product-service \
           order-service notification-service recommendation-service; do
  cd $svc && npm install && cd ..
done
cd frontend && npm install && cd ..

# Copy env files
for svc in api-gateway auth-service user-service product-service \
           order-service notification-service recommendation-service; do
  cp $svc/.env.example $svc/.env
done
```

---

## 9. Phase 3 — Run on WSL Ubuntu

### Start infrastructure (Docker only)

```bash
cd docker-compose
docker compose up -d \
  postgres-auth postgres-user postgres-order \
  mongodb redis zookeeper kafka kafka-ui
sleep 30   # Wait for Kafka
docker compose ps
```

### Start microservices locally (8 terminals)

```bash
cd auth-service           && npm run dev   # Terminal 1
cd user-service           && npm run dev   # Terminal 2
cd product-service        && npm run dev   # Terminal 3
cd order-service          && npm run dev   # Terminal 4
cd notification-service   && npm run dev   # Terminal 5
cd recommendation-service && npm run dev   # Terminal 6
cd api-gateway            && npm run dev   # Terminal 7
cd frontend               && npm run dev   # Terminal 8
```

### Verify

```bash
curl http://localhost:3000/api/health
open http://localhost:5173    # Frontend
open http://localhost:8080    # Kafka UI
```

---

## 10. Phase 4 — Dockerize All Services

```bash
DOCKERHUB_USER="your-dockerhub-username"
VERSION="1.0.0"

for svc in api-gateway auth-service user-service product-service \
           order-service notification-service recommendation-service frontend; do
  docker build --platform linux/amd64 \
    -t $DOCKERHUB_USER/codekerdos-$svc:$VERSION \
    -t $DOCKERHUB_USER/codekerdos-$svc:latest \
    ./$svc/
done

# Push all images
docker login
for svc in api-gateway auth-service user-service product-service \
           order-service notification-service recommendation-service frontend; do
  docker push $DOCKERHUB_USER/codekerdos-$svc:latest
done
```

---

## 11. Phase 5 — Docker Compose Full Stack

```bash
cd docker-compose

# Start everything (builds images if not built)
docker compose up -d --build

# Watch logs
docker compose logs -f

# Check health
docker compose ps

# Quick API test
BASE="http://localhost:3000"

# Register
curl -s -X POST $BASE/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email":"dev@codekerdos.dev","password":"Dev1234!","firstName":"Dev","lastName":"User"}'

# Login + get token
TOKEN=$(curl -s -X POST $BASE/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"dev@codekerdos.dev","password":"Dev1234!"}' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['accessToken'])")

# List courses
curl $BASE/api/products -H "Authorization: Bearer $TOKEN"

# Create course (need admin/instructor role)
curl -X POST $BASE/api/products \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"title":"Docker Mastery","description":"Learn Docker end to end","price":49.99,"category":"course","tags":["docker","devops"]}'

# Stop + cleanup
docker compose down -v
```

---

## 12. Phase 6 — AWS Manual Deployment

### Prerequisites

```bash
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
unzip awscliv2.zip && sudo ./aws/install
aws configure   # Set region: ap-south-1
```

### Run scripts in order

```bash
cd aws-deployment/scripts
nano 00-variables.sh          # Set your account ID, region, DockerHub username

./01-iam-setup.sh             # ~2 min  — IAM users, EC2 role
./02-vpc-setup.sh             # ~5 min  — VPC, subnets, IGW, NAT, SGs
./03a-rds-setup.sh            # ~10 min — RDS PostgreSQL
./03b-cache-mongo-setup.sh    # ~15 min — ElastiCache Redis + DocumentDB
./03c-msk-kafka-setup.sh      # ~25 min — MSK Kafka (slowest)
./04-ec2-setup.sh             # ~5 min  — Bastion + 2 App Servers
./05-alb-asg-setup.sh         # ~5 min  — ALB + Target Groups + ASG
./06a-ssm-secrets.sh          # ~1 min  — Push all env vars to SSM
./06b-cloudwatch.sh           # ~2 min  — Log groups + CloudWatch alarms
./07-docker-push.sh 1.0.0     # ~10 min — Build + push Docker images
./08-verify.sh                # ~2 min  — Health checks + smoke tests
```

### AWS Resources Created

| Resource              | Type              | Purpose                          |
|-----------------------|-------------------|----------------------------------|
| VPC                   | 10.0.0.0/16       | Isolated network                 |
| Public Subnets ×2     | 10.0.1-2.0/24     | ALB, Bastion, NAT                |
| Private Subnets ×2    | 10.0.10-11.0/24   | App servers, all databases       |
| ALB                   | internet-facing   | HTTPS entry point                |
| EC2 App Servers ×2    | t3.medium         | Run all Docker services          |
| EC2 Bastion           | t3.micro          | SSH jump host                    |
| Auto Scaling Group    | min=2, max=6      | Scale on CPU > 70%               |
| RDS PostgreSQL        | db.t3.micro       | auth_db, user_db, order_db       |
| DocumentDB            | db.t3.medium      | product_db, recommendation_db    |
| ElastiCache Redis     | cache.t3.micro    | Product cache                    |
| MSK Kafka             | kafka.t3.small ×2 | Event streaming                  |
| SSM Parameter Store   | SecureString      | All service env vars (encrypted) |
| CloudWatch            | Log groups        | /codekerdos/* 14-day retention   |

### SSH Access

```bash
# Bastion (public subnet)
ssh -i ~/.ssh/codekerdos-key.pem ec2-user@<BASTION_IP>

# App server (private — via bastion)
ssh -i codekerdos-key.pem ec2-user@<APP_PRIVATE_IP>

# Check running services
docker ps
docker logs api-gateway --tail=50 -f

# No SSH needed — use SSM
aws ssm start-session --target <INSTANCE_ID>
```

### Estimated Monthly Cost (ap-south-1)

| Resource             | Cost  |
|----------------------|-------|
| EC2 t3.medium ×2     | ~$30  |
| EC2 Bastion          | ~$8   |
| RDS db.t3.micro      | ~$15  |
| DocumentDB           | ~$55  |
| ElastiCache          | ~$12  |
| MSK Kafka            | ~$50  |
| ALB + NAT Gateway    | ~$55  |
| **Total**            | **~$225/mo** |

> 💡 **Budget option**: Single t3.large EC2 + self-managed DBs on same instance ≈ $30/month

---

## 13. Phase 7 — Terraform Infrastructure as Code

### Setup

```bash
# Install Terraform 1.6+
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor \
  -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
  https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform
terraform --version
```

### S3 Backend (run once)

```bash
aws s3api create-bucket \
  --bucket codekerdos-terraform-state \
  --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1

aws s3api put-bucket-versioning \
  --bucket codekerdos-terraform-state \
  --versioning-configuration Status=Enabled

aws dynamodb create-table \
  --table-name codekerdos-tf-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-south-1
```

### Deploy

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars   # Set passwords

terraform init
terraform plan -out=tfplan
terraform apply tfplan

# Get outputs
terraform output alb_dns_name
terraform output eks_cluster_name
```

### Modules

```
modules/
├── vpc/          VPC + subnets + IGW + NAT + route tables + SGs
├── rds/          PostgreSQL + parameter group + subnet group
├── elasticache/  Redis cluster
├── docdb/        DocumentDB cluster + instance
├── msk/          MSK Kafka + configuration
├── alb/          ALB + target groups + listeners
└── eks/          EKS cluster + managed node group + IAM roles
```

---

## 14. Phase 8 — Kubernetes on EKS

### Setup tools

```bash
# kubectl
curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl && sudo mv kubectl /usr/local/bin/

# eksctl
curl --silent --location "https://github.com/weaveworks/eksctl/releases/latest/download/eksctl_$(uname -s)_amd64.tar.gz" | tar xz -C /tmp
sudo mv /tmp/eksctl /usr/local/bin/

# Helm
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

### Create EKS Cluster

```bash
eksctl create cluster \
  --name codekerdos-cluster \
  --region ap-south-1 \
  --version 1.28 \
  --nodegroup-name standard-nodes \
  --node-type t3.medium \
  --nodes 3 --nodes-min 2 --nodes-max 6 \
  --managed

aws eks update-kubeconfig --region ap-south-1 --name codekerdos-cluster
kubectl get nodes
```

### Install AWS Load Balancer Controller

```bash
helm repo add eks https://aws.github.io/eks-charts && helm repo update
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=codekerdos-cluster \
  --set serviceAccount.create=true \
  --set region=ap-south-1
```

### Deploy CodeKerdos

```bash
cd k8s-manifests

# Edit image names before applying
sed -i 's/YOUR_DOCKERHUB/yourdockerhubuser/g' deployments/all-deployments.yaml

# Apply in order
kubectl apply -f namespaces/
kubectl apply -f configmaps/
kubectl apply -f secrets/        # Edit base64 values first!
kubectl apply -f deployments/
kubectl apply -f services/
kubectl apply -f ingress/
kubectl apply -f hpa/

# Monitor
kubectl get pods -n codekerdos -w
kubectl get ingress -n codekerdos
```

### Common kubectl Commands

```bash
kubectl logs -f deployment/api-gateway -n codekerdos
kubectl exec -it deployment/api-gateway -n codekerdos -- sh
kubectl get hpa -n codekerdos
kubectl rollout restart deployment/auth-service -n codekerdos
kubectl rollout undo deployment/auth-service -n codekerdos   # rollback
kubectl describe pod <name> -n codekerdos                    # debug
kubectl port-forward service/api-gateway 3000:3000 -n codekerdos
```

---

## 15. Phase 9 — CI/CD Pipelines

### GitHub Actions

File: `.github/workflows/deploy.yml` (copy from `ci-cd/github-actions/deploy.yml`)

**Required Secrets** (Settings → Secrets → Actions):

| Secret                   | Value                        |
|--------------------------|------------------------------|
| `DOCKERHUB_USERNAME`     | Your DockerHub username      |
| `DOCKERHUB_TOKEN`        | DockerHub access token       |
| `AWS_ACCESS_KEY_ID`      | IAM deploy user key          |
| `AWS_SECRET_ACCESS_KEY`  | IAM deploy user secret       |

**Pipeline Stages:**
```
Push to main
  → [Parallel] Test all 7 services (npm ci + npm test)
  → Security scan (Trivy + npm audit)
  → [Parallel] Docker build all 8 images (linux/amd64)
  → Push to DockerHub (tagged + latest)
  → Deploy to EKS (kubectl apply + set image + rollout status)
  → Smoke test (ALB health checks)
  → Notify (success/failure)
```

### Jenkins

File: `ci-cd/jenkins/Jenkinsfile`

**Install Jenkins:**
```bash
sudo apt-get install -y jenkins openjdk-17-jdk
sudo systemctl start jenkins
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
```

**Required Plugins:** Docker Pipeline, AWS Steps, Kubernetes CLI, Blue Ocean

**Required Credentials:**

| ID                       | Type              | Value              |
|--------------------------|-------------------|--------------------|
| `dockerhub-credentials`  | Username/Password | DockerHub login    |
| `aws-credentials`        | AWS Credentials   | IAM key + secret   |

**Jenkins Pipeline Stages:**
```
Checkout → Install & Lint (parallel) → Unit Tests (parallel)
→ Security Scan → Docker Build (parallel) → Push to DockerHub
→ Deploy to EKS → Smoke Test
```

---

## 16. Phase 10 — Monitoring & Logging

### Start monitoring stack

```bash
# Alongside main services
docker compose \
  -f docker-compose/docker-compose.yml \
  -f monitoring/docker-compose.monitoring.yml \
  up -d

# Check
docker ps | grep -E "prometheus|grafana|elastic|kibana|logstash|filebeat"
```

### Access URLs

| Tool          | URL                         | Credentials                       |
|---------------|-----------------------------|-----------------------------------|
| Prometheus    | http://localhost:9090        | —                                 |
| Grafana       | http://localhost:3030        | admin / codekerdos_grafana_2024!  |
| Alertmanager  | http://localhost:9093        | —                                 |
| Kibana        | http://localhost:5601        | —                                 |
| Elasticsearch | http://localhost:9200        | —                                 |

### Setup Elasticsearch + Kibana (run once)

```bash
chmod +x logging/elasticsearch/setup-elasticsearch.sh
./logging/elasticsearch/setup-elasticsearch.sh

chmod +x logging/kibana/setup-kibana.sh
./logging/kibana/setup-kibana.sh
```

### Key PromQL Queries

```promql
# Request rate per service
rate(http_requests_total[5m])

# Error rate > 5%
rate(http_requests_total{status=~"5.."}[5m]) / rate(http_requests_total[5m]) > 0.05

# P95 latency (ms)
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m])) * 1000

# CPU per service
rate(process_cpu_seconds_total[5m]) * 100

# Memory (MB)
process_resident_memory_bytes / 1024 / 1024
```

### Grafana Dashboard

Auto-imported: **CodeKerdos — Platform Overview**
- Services Health (stat panel — 7=green, <5=red)
- HTTP Request Rate (time series per service)
- Error Rate 5xx (time series, red)
- P95 Response Latency (ms)
- CPU + Memory per service
- Kafka messages per topic

### Alerting Rules

| Alert              | Threshold                  | Severity |
|--------------------|---------------------------|----------|
| ServiceDown        | Service unreachable > 1m   | Critical |
| HighErrorRate      | 5xx > 5% for 2m            | Warning  |
| HighLatency        | P95 > 2s for 5m            | Warning  |
| HighCPUUsage       | CPU > 80% for 5m           | Warning  |
| HighMemoryUsage    | Memory > 85% for 5m        | Warning  |
| LowDiskSpace       | Disk > 85% for 5m          | Warning  |
| PodCrashLooping    | Restarts > 0 in 15m        | Critical |

Alerts go to: Email + optionally Slack (configure in `monitoring/alertmanager/alertmanager.yml`)

### Kibana KQL Queries

```
# All errors
level : "ERROR"

# Auth service logs
service : "auth-service"

# Failed logins
service : "auth-service" AND message : "Invalid credentials"

# Order events
service : "order-service" AND message : "Order created"

# Kafka published events
message : "Event published"

# Cache hits
message : "Cache HIT"

# Last hour errors only
level : "ERROR" AND @timestamp > now-1h
```

### EKS Monitoring (Helm)

```bash
# Prometheus + Grafana
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm install prometheus prometheus-community/kube-prometheus-stack \
  -n codekerdos-monitoring --create-namespace \
  --set grafana.adminPassword=codekerdos_grafana_2024!

# ELK
helm repo add elastic https://helm.elastic.co
helm install elasticsearch elastic/elasticsearch -n codekerdos-logging --create-namespace
helm install kibana elastic/kibana -n codekerdos-logging
helm install logstash elastic/logstash -n codekerdos-logging
helm install filebeat elastic/filebeat -n codekerdos-logging
```

---

## 17. API Reference

### Auth `/api/auth`

| Method | Endpoint   | Auth | Description               |
|--------|------------|------|---------------------------|
| POST   | /register  | No   | Register + get tokens     |
| POST   | /login     | No   | Login + get tokens        |
| POST   | /refresh   | No   | Refresh access token      |
| POST   | /logout    | Yes  | Revoke refresh token      |
| GET    | /me        | Yes  | Get current user          |
| GET    | /validate  | No   | Validate token (internal) |

### Products `/api/products`

| Method | Endpoint        | Auth              | Description            |
|--------|-----------------|-------------------|------------------------|
| GET    | /               | Yes               | List (search/filter)   |
| GET    | /:id            | Yes               | Get product + cached   |
| POST   | /               | Admin/Instructor  | Create product         |
| PUT    | /:id            | Admin/Instructor  | Update + invalidate cache |
| DELETE | /:id            | Admin             | Soft-delete            |
| POST   | /:id/reviews    | Yes               | Add review             |

**GET / query params:** `?page=1&limit=12&category=course&search=docker&minPrice=10&maxPrice=100&sort=-createdAt`

### Orders `/api/orders`

| Method | Endpoint      | Auth   | Description             |
|--------|---------------|--------|-------------------------|
| GET    | /             | Yes    | My orders               |
| GET    | /stats        | Admin  | Revenue by status       |
| GET    | /:id          | Yes    | Order details           |
| POST   | /             | Yes    | Create → Kafka event    |
| PATCH  | /:id/cancel   | Yes    | Cancel → Kafka event    |

### Recommendations `/api/recommendations`

| Method | Endpoint    | Auth | Description                        |
|--------|-------------|------|------------------------------------|
| GET    | /           | Yes  | Personalised (collaborative+content)|
| GET    | /trending   | No   | Trending last 7 days               |
| POST   | /interact   | Yes  | Record interaction                 |

---

## 18. Security

| Layer             | Implementation                                     |
|-------------------|----------------------------------------------------|
| Authentication    | JWT (7d) + Refresh Token (30d, rotated on use)     |
| Password Hashing  | bcrypt, 12 salt rounds                             |
| Transport         | HTTPS via ALB + ACM Certificate                   |
| Rate Limiting     | 100 req/15min global · 20/15min auth endpoints    |
| Input Validation  | Joi schemas on all POST/PUT body                  |
| Security Headers  | Helmet.js (CSP, HSTS, X-Frame, XSS protection)   |
| CORS              | Locked to ALB/frontend domain                    |
| Secrets           | AWS SSM Parameter Store (KMS-encrypted)           |
| Network           | All backends in private subnets, no public IPs    |
| IAM               | Least-privilege roles per component               |
| DB Access         | No public access — accessed only from app SG      |
| Containers        | Non-root user in all Dockerfiles                  |
| Image Scanning    | Trivy in CI/CD (CRITICAL/HIGH fail build)         |

---

## 19. Project Structure

```
codekerdos/
├── api-gateway/                     Port 3000 — JWT proxy + rate limiting
├── auth-service/                    Port 3001 — JWT auth + RBAC
├── user-service/                    Port 3002 — PostgreSQL profiles
├── product-service/                 Port 3003 — MongoDB + Redis cache
├── order-service/                   Port 3004 — Orders + Kafka producer
├── notification-service/            Port 3005 — Kafka consumer + email
├── recommendation-service/          Port 3006 — ML recommendations
├── frontend/                        React 18 + Vite + Nginx
│
├── docker-compose/
│   └── docker-compose.yml           Full local stack
│
├── aws-deployment/
│   └── scripts/
│       ├── 00-variables.sh          Set your AWS variables here
│       ├── 01-iam-setup.sh          IAM users + EC2 role
│       ├── 02-vpc-setup.sh          VPC + subnets + security groups
│       ├── 03a-rds-setup.sh         RDS PostgreSQL
│       ├── 03b-cache-mongo-setup.sh ElastiCache Redis + DocumentDB
│       ├── 03c-msk-kafka-setup.sh   MSK Kafka
│       ├── 04-ec2-setup.sh          Bastion + App Servers
│       ├── 05-alb-asg-setup.sh      ALB + Auto Scaling Group
│       ├── 06a-ssm-secrets.sh       Push secrets to SSM
│       ├── 06b-cloudwatch.sh        Log groups + alarms
│       ├── 07-docker-push.sh        Build + push Docker images
│       └── 08-verify.sh             Smoke tests
│
├── terraform/
│   ├── main.tf / variables.tf / outputs.tf
│   └── modules/ vpc/ rds/ elasticache/ docdb/ msk/ alb/ eks/
│
├── k8s-manifests/
│   ├── namespaces/  configmaps/  secrets/
│   ├── deployments/ services/    ingress/  hpa/
│
├── ci-cd/
│   ├── github-actions/deploy.yml    5-stage GitHub Actions pipeline
│   └── jenkins/Jenkinsfile          8-stage Jenkins pipeline
│
├── monitoring/
│   ├── prometheus/ prometheus.yml + alert-rules.yml
│   ├── alertmanager/ alertmanager.yml
│   ├── grafana/ codekerdos-dashboard.json
│   └── docker-compose.monitoring.yml
│
├── logging/
│   ├── logstash/ logstash.conf
│   ├── filebeat/ filebeat.yml
│   ├── elasticsearch/ setup-elasticsearch.sh
│   └── kibana/ setup-kibana.sh
│
├── start-local.sh                   One-command local startup
├── .gitignore
└── README.md                        This file
```

---

## 20. Troubleshooting

### DB connection error on startup
```bash
docker exec auth-service env | grep DB_
docker exec auth-service sh -c "nc -zv \$DB_HOST \$DB_PORT && echo OK"
docker logs postgres-auth --tail=30
```

### Kafka consumer not receiving messages
```bash
docker exec kafka kafka-consumer-groups.sh \
  --bootstrap-server localhost:9092 \
  --describe --group notification-group
docker exec kafka kafka-topics.sh --bootstrap-server localhost:9092 --list
```

### Redis not caching
```bash
docker exec redis redis-cli -a redis123 KEYS "product:*"
docker exec redis redis-cli -a redis123 MONITOR   # real-time
docker exec redis redis-cli -a redis123 FLUSHALL  # clear (dev only)
```

### Pod CrashLoopBackOff
```bash
kubectl describe pod <pod-name> -n codekerdos
kubectl logs <pod-name> -n codekerdos --previous
kubectl get events -n codekerdos --sort-by='.lastTimestamp'
```

### GitHub Actions failing
```
Check: Settings → Secrets → Actions → all 4 secrets set
Check: DockerHub token permissions (read/write/delete)
Check: IAM user has correct policies
```

### Full reset
```bash
docker compose down -v && docker system prune -f && docker compose up -d --build
```

### Terraform state locked
```bash
terraform force-unlock <LOCK_ID>   # ID shown in the error message
```

---

## Quick Reference

```bash
# Local dev
./start-local.sh

# Docker Compose
docker compose -f docker-compose/docker-compose.yml up -d --build
docker compose -f docker-compose/docker-compose.yml logs -f
docker compose -f docker-compose/docker-compose.yml down -v

# Kubernetes
kubectl get pods -n codekerdos -w
kubectl logs -f deployment/api-gateway -n codekerdos
kubectl rollout restart deployment/auth-service -n codekerdos
kubectl get hpa -n codekerdos

# Terraform
cd terraform && terraform init && terraform plan && terraform apply
terraform output alb_dns_name

# AWS
aws logs tail /codekerdos/api-gateway --follow
aws eks update-kubeconfig --name codekerdos-cluster --region ap-south-1
aws ssm get-parameter --name /codekerdos/env/api-gateway --with-decryption

# GitHub push
git add . && git commit -m "feat: your message" && git push origin main
```

---

*CodeKerdos — Built for DevOps & Cloud learning*
*Node.js · React · PostgreSQL · MongoDB · Redis · Kafka · Docker · Kubernetes · AWS · Terraform · GitHub Actions · Jenkins · Prometheus · Grafana · ELK*
