resource "aws_db_subnet_group" "app" {
  name       = "${var.project}-db-subnets"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${var.project}-db-subnets"
  }
}

resource "aws_security_group" "db" {
  name        = "${var.project}-db-sg"
  description = "Database: PostgreSQL from the app tasks only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from the app tasks only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.tasks_security_group_id]
  }

  ingress {
    description     = "PostgreSQL from the order worker Lambda"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.worker_security_group_id]
  }
}

resource "random_password" "db" {
  length  = 24
  special = false

  keepers = {
    version = "2"
  }
}

resource "aws_secretsmanager_secret" "db" {
  name = "${var.project}/db"

  # Delete immediately on destroy. The default recovery window
  # keeps the name reserved for days after a teardown, which
  # blocked a same-day rebuild (Day 5) with "already scheduled
  # for deletion". This secret holds a generated password for a
  # demo stack, so there is nothing to recover.
  recovery_window_in_days = 0

  tags = {
    Name = "${var.project}-db-secret"
  }
}

resource "aws_secretsmanager_secret_version" "db" {
  secret_id = aws_secretsmanager_secret.db.id

  secret_string = jsonencode({
    username = "appadmin"
    password = random_password.db.result
  })
}

resource "aws_db_instance" "app" {
  identifier     = "${var.project}-db"
  engine         = "postgres"
  engine_version = "16.16"
  instance_class = "db.t4g.micro"

  allocated_storage       = 20
  storage_type            = "gp3"
  storage_encrypted       = true
  db_name                 = "appdb"
  username                = "appadmin"
  password                = random_password.db.result
  db_subnet_group_name    = aws_db_subnet_group.app.name
  vpc_security_group_ids  = [aws_security_group.db.id]
  publicly_accessible     = false
  multi_az                = false
  backup_retention_period = 7
  skip_final_snapshot     = true
  deletion_protection     = false

  tags = {
    Name = "${var.project}-db"
  }
}

resource "aws_iam_role_policy" "read_db_secret" {
  name = "${var.project}-read-db-secret"
  role = var.task_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadDbSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [aws_secretsmanager_secret.db.arn]
      }
    ]
  })
}



