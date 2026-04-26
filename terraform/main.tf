terraform {
  required_version = ">= 1.5.0"
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.12"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.25"
    }
  }
}

# Variables
variable "kafka_replica_count" {
  description = "Number of Kafka brokers"
  type        = number
  default     = 2
}

variable "kafka_version" {
  description = "Kafka version via Bitnami chart"
  type        = string
  default     = "26.8.0"
}

variable "kafka_topic_name" {
  description = "Kafka topic name"
  type        = string
  default     = "posts"
}

variable "kafka_topic_partitions" {
  description = "Number of partitions for the posts topic"
  type        = number
  default     = 6
}

variable "kafka_topic_replication_factor" {
  description = "Replication factor for the posts topic"
  type        = number
  default     = 2
}

# Namespace
resource "kubernetes_namespace" "kafka" {
  metadata {
    name = "kafka"
    labels = {
      "managed-by" = "terraform"
    }
  }
}

resource "kubernetes_namespace" "kafka_apps" {
  metadata {
    name = "kafka-apps"
    labels = {
      "managed-by" = "terraform"
    }
  }
}

# Kafka via Helm - Bitnami chart
resource "helm_release" "kafka" {
  name       = "kafka"
  repository = "https://charts.bitnami.com/bitnami"
  chart      = "kafka"
  version    = var.kafka_version
  namespace  = kubernetes_namespace.kafka.metadata[0].name

  values = [
    <<-EOT
    replicaCount: ${var.kafka_replica_count}
    provisioning:
      enabled: true
      topics:
        - name: ${var.kafka_topic_name}
          partitions: ${var.kafka_topic_partitions}
          replicationFactor: ${var.kafka_topic_replication_factor}
          config:
            retention.ms: "604800000"
            cleanup.policy: delete
            min.insync.replicas: "1"
    extraConfig: |
      auto.create.topics.enable=false
      default.replication.factor=${var.kafka_topic_replication_factor}
      min.insync.replicas=1
    persistence:
      enabled: true
      size: 8Gi
    resources:
      requests:
        cpu: 250m
        memory: 512Mi
      limits:
        cpu: 1000m
        memory: 1Gi
    EOT
  ]

  depends_on = [kubernetes_namespace.kafka]
}

# Outputs
output "kafka_bootstrap_server" {
  description = "Kafka bootstrap server address"
  value       = "kafka.kafka.svc.cluster.local:9092"
}

output "kafka_topic" {
  description = "Kafka topic name"
  value       = var.kafka_topic_name
}
