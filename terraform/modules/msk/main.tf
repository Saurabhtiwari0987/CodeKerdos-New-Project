variable "project"           { type = string }
variable "environment"       { type = string }
variable "vpc_id"            { type = string }
variable "subnet_ids"        { type = list(string) }
variable "security_group_id" { type = string }

resource "aws_msk_configuration" "main" {
  kafka_versions = ["3.5.1"]
  name           = "${var.project}-kafka-config"

  server_properties = <<PROPERTIES
auto.create.topics.enable=true
log.retention.hours=168
num.partitions=3
default.replication.factor=2
min.insync.replicas=1
log.cleanup.policy=delete
PROPERTIES
}

resource "aws_msk_cluster" "main" {
  cluster_name           = "${var.project}-kafka"
  kafka_version          = "3.5.1"
  number_of_broker_nodes = 2

  broker_node_group_info {
    instance_type  = "kafka.t3.small"
    client_subnets = var.subnet_ids
    security_groups = [var.security_group_id]

    storage_info {
      ebs_storage_info {
        volume_size = 20
      }
    }
  }

  configuration_info {
    arn      = aws_msk_configuration.main.arn
    revision = aws_msk_configuration.main.latest_revision
  }

  encryption_info {
    encryption_in_transit {
      client_broker = "TLS_PLAINTEXT"
      in_cluster    = true
    }
  }

  tags = { Name = "${var.project}-kafka" }
}

output "bootstrap_brokers" {
  value     = aws_msk_cluster.main.bootstrap_brokers_tls
  sensitive = true
}
output "cluster_arn" { value = aws_msk_cluster.main.arn }
