# Kafka Observability Strategy

## Overview

This document outlines the monitoring and alerting strategy for the Kafka cluster deployed on Kubernetes.

## Metrics Collection — Prometheus + JMX Exporter

Kafka exposes JMX metrics. We collect these using the JMX Exporter sidecar and scrape with Prometheus.

### Enable JMX Exporter in Helm values

```yaml
metrics:
  kafka:
    enabled: true
  jmx:
    enabled: true
  serviceMonitor:
    enabled: true
    namespace: monitoring
```

## Key Metrics To Monitor

| Metric | Alert Threshold | Meaning |
|---|---|---|
| `kafka_server_replicamanager_underreplicatedpartitions` | > 0 | Replicas falling behind |
| `kafka_controller_kafkacontroller_activecontrollercount` | != 1 | No active controller |
| `kafka_server_brokertopicmetrics_messagesinpersec` | Sudden drop | Producer issues |
| `kafka_consumer_fetch_manager_metrics_records_lag` | > 10000 | Consumer falling behind |
| `kafka_server_replicamanager_offlinereplicacount` | > 0 | Broker down |

## Grafana Dashboards

Import dashboard ID **7589** from Grafana.com — this is the official Kafka overview dashboard covering:
- Broker health
- Topic throughput
- Consumer lag
- Partition distribution

## Alerting Rules — Prometheus Alertmanager

```yaml
groups:
  - name: kafka-alerts
    rules:
      - alert: KafkaUnderReplicatedPartitions
        expr: kafka_server_replicamanager_underreplicatedpartitions > 0
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "Kafka has under-replicated partitions"

      - alert: KafkaConsumerLagHigh
        expr: kafka_consumer_fetch_manager_metrics_records_lag > 10000
        for: 10m
        labels:
          severity: critical
        annotations:
          summary: "Kafka consumer lag is too high"

      - alert: KafkaBrokerDown
        expr: kafka_server_replicamanager_offlinereplicacount > 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "Kafka broker is offline"
```

## Stack Deployment

```bash
# Install Prometheus stack
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace

# Access Grafana
kubectl port-forward svc/prometheus-grafana 3000:80 -n monitoring
# Default credentials: admin/prom-operator
```
