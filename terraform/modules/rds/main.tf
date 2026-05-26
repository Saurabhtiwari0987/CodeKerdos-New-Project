variable "project"           { type = string }
variable "environment"       { type = string }
variable "vpc_id"            { type = string }
variable "subnet_ids"        { type = list(string) }
variable "db_security_group" { type = string }
variable "db_password"       { type = string; sensitive = true }

resource "aws_db_subnet_group" "main" {
  name       = "${var.project}-db-subnet-group"
  subnet_ids = var.subnet_ids
  tags       = { Name = "${var.project}-db-subnet-group" }
}

resource "aws_db_parameter_group" "postgres" {
  name   = "${var.project}-postgres16"
  family = "postgres16"

  parameter {
    name  = "max_connections"
    value = "200"
  }
  parameter {
    name  = "log_statement"
    value = "ddl"
  }
}

resource "aws_db_instance" "main" {
  identifier              = "${var.project}-postgres"
  engine                  = "postgres"
  engine_version          = "16.1"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  max_allocated_storage   = 100
  storage_type            = "gp3"
  storage_encrypted       = true
  db_name                 = "codekerdos"
  username                = "codekerdos_admin"
  password                = var.db_password
  db_subnet_group_name    = aws_db_subnet_group.main.name
  vpc_security_group_ids  = [var.db_security_group]
  parameter_group_name    = aws_db_parameter_group.postgres.name
  backup_retention_period = 7
  skip_final_snapshot     = false
  final_snapshot_identifier = "${var.project}-final-snapshot"
  deletion_protection     = true
  publicly_accessible     = false
  enabled_cloudwatch_logs_exports = ["postgresql"]

  tags = { Name = "${var.project}-postgres" }
}

output "endpoint" { value = aws_db_instance.main.address; sensitive = true }
output "port"     { value = aws_db_instance.main.port }
