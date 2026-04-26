# Kafka Kubernetes Platform

Event-driven Kafka infrastructure with producer and consumer microservices deployed on Kubernetes using Infrastructure as Code.

## Architecture Overview

```
[Producer] --> [Kafka Broker 1] --> [Consumer]
                    |
              [Kafka Broker 2]
                    |
              [Zookeeper]
```

## Repository Structure

```
.
├── docker-compose.yml          # Local development setup
├── docker/
│   ├── producer/Dockerfile     # Improved producer image
│   └── consumer/Dockerfile     # Improved consumer image
├── kubernetes/
│   ├── namespace.yaml          # Namespace + RBAC
│   ├── kafka/
│   │   └── kafka-values.yaml   # Helm values for Kafka
│   ├── producer/
│   │   └── deployment.yaml     # Producer K8s deployment
│   └── consumer/
│       └── deployment.yaml     # Consumer K8s deployment
├── terraform/
│   └── main.tf                 # IaC for full infrastructure
└── observability/
    └── OBSERVABILITY.md        # Monitoring and alerting strategy
```

---

## 1. Kafka Topic Design Decision

**Topic:** `posts`
**Partitions:** 6
**Replication Factor:** 2

### Reasoning

**Partitions (6):**
- Allows up to 6 consumers in parallel within the same consumer group
- Provides horizontal scalability as load grows
- 6 partitions across 2 brokers = 3 partitions per broker — balanced distribution

**Replication Factor (2):**
- Every message is stored on 2 brokers
- If one broker goes down the other has a complete copy
- With 2 brokers this is the maximum safe replication factor
- `min.insync.replicas=1` — producer can still write if one broker is available

**To add more brokers later:**
```bash
# Just change the variable and apply
terraform apply -var="kafka_replica_count=3"
```

**To upgrade Kafka version:**
```bash
terraform apply -var="kafka_version=27.0.0"
```

---

## 2. Docker Improvements

The original Dockerfiles were improved with:

- **Multi-stage builds** — separates build dependencies from runtime, smaller final image
- **Non-root user** — runs as `appuser` not root for security
- **Read-only filesystem** — container filesystem is immutable
- **No unnecessary capabilities** — all Linux capabilities dropped
- **Health checks** — container reports its own health to Kubernetes
- **Layer caching** — requirements installed before code copy for faster rebuilds

---

## 3. Local Development Setup

Start the full stack locally:

```bash
# Start everything
docker compose up -d

# Check all services are running
docker compose ps

# View producer logs
docker compose logs -f producer

# View consumer logs
docker compose logs -f consumer

# Access Kafka UI at http://localhost:8080
# View topics, messages, consumer groups visually

# Stop everything
docker compose down -v
```

---

## 4. Kubernetes Deployment

### Prerequisites
- minikube or any Kubernetes cluster
- kubectl configured
- Helm 3 installed

### Deploy

```bash
# Start minikube
minikube start --memory=4096 --cpus=2

# Apply namespace and RBAC
kubectl apply -f kubernetes/namespace.yaml

# Add Bitnami Helm repo
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update

# Deploy Kafka
helm install kafka bitnami/kafka \
  --namespace kafka \
  --create-namespace \
  -f kubernetes/kafka/kafka-values.yaml

# Wait for Kafka to be ready
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=kafka \
  --namespace kafka --timeout=120s

# Deploy producer and consumer
kubectl apply -f kubernetes/producer/deployment.yaml
kubectl apply -f kubernetes/consumer/deployment.yaml

# Verify everything is running
kubectl get pods -n kafka
kubectl get pods -n kafka-apps
```

### Verify Kafka Topic

```bash
# Port-forward to Kafka
kubectl port-forward svc/kafka 9092:9092 -n kafka

# List topics
kafka-topics --bootstrap-server localhost:9092 --list

# Describe the posts topic
kafka-topics --bootstrap-server localhost:9092 --describe --topic posts
```

---

## 5. IaC with Terraform

```bash
# Initialise
cd terraform
terraform init

# Plan
terraform plan

# Apply
terraform apply

# Upgrade Kafka version
terraform apply -var="kafka_version=27.0.0"

# Add more brokers
terraform apply -var="kafka_replica_count=3"

# Change partition count (requires topic recreation)
terraform apply -var="kafka_topic_partitions=12"
```

---

## 6. Assumptions Made

- Minikube used for local Kubernetes — production would use managed K8s (AKS/EKS/GKE)
- Container images for producer and consumer are pre-built and available in a registry
- Zookeeper mode used (not KRaft) as it is more stable for this setup
- `min.insync.replicas=1` chosen to allow writes even with one broker down — production may require 2
- No TLS configured for local — production would add TLS and SASL authentication

---

## 7. Observability

See [observability/OBSERVABILITY.md](observability/OBSERVABILITY.md) for full monitoring and alerting strategy including Prometheus metrics, Grafana dashboards and Alertmanager rules.
