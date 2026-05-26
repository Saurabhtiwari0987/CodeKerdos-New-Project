variable "project"           { type = string }
variable "environment"       { type = string }
variable "vpc_id"            { type = string }
variable "subnet_ids"        { type = list(string) }
variable "security_group_id" { type = string }
variable "master_password"   { type = string; sensitive = true }

resource "aws_docdb_subnet_group" "main" {
  name       = "${var.project}-docdb-subnet-group"
  subnet_ids = var.subnet_ids
  tags       = { Name = "${var.project}-docdb-subnet-group" }
}

resource "aws_docdb_cluster" "main" {
  cluster_identifier      = "${var.project}-docdb"
  engine                  = "docdb"
  master_username         = "codekerdos_mongo"
  master_password         = var.master_password
  db_subnet_group_name    = aws_docdb_subnet_group.main.name
  vpc_security_group_ids  = [var.security_group_id]
  storage_encrypted       = true
  backup_retention_period = 7
  skip_final_snapshot     = false
  final_snapshot_identifier = "${var.project}-docdb-final-snapshot"
  deletion_protection     = true
  tags                    = { Name = "${var.project}-docdb" }
}

resource "aws_docdb_cluster_instance" "main" {
  count              = 1
  identifier         = "${var.project}-docdb-instance-${count.index}"
  cluster_identifier = aws_docdb_cluster.main.id
  instance_class     = "db.t3.medium"
}

output "endpoint" {
  value     = aws_docdb_cluster.main.endpoint
  sensitive = true
}
output "port" { value = 27017 }
