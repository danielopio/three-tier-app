resource "aws_sqs_queue" "orders_dlq" {
  name                      = "${var.project}-orders-dlq"
  message_retention_seconds = 1209600

  tags = {
    Name = "${var.project}-orders-dlq"
  }
}

resource "aws_sqs_queue" "orders" {
  name                       = "${var.project}-orders"
  visibility_timeout_seconds = 60

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.orders_dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Name = "${var.project}-orders"
  }
}

resource "aws_security_group" "worker" {
  name        = "${var.project}-worker-sg"
  description = "Order worker Lambda: outbound to the database and AWS APIs"
  vpc_id      = var.vpc_id

  egress {
    description = "Outbound via NAT and to the database"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}


resource "aws_ecr_repository" "worker" {
  name                 = "${var.project}-worker"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = "${var.project}-worker-ecr"
  }
}

resource "aws_cloudwatch_log_group" "worker" {
  name              = "/aws/lambda/${var.project}-order-worker"
  retention_in_days = 7
}

resource "aws_cloudwatch_log_group" "status" {
  name              = "/aws/lambda/${var.project}-order-status"
  retention_in_days = 7
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "worker" {
  name               = "${var.project}-order-worker-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

resource "aws_iam_role_policy_attachment" "worker_vpc" {
  role       = aws_iam_role.worker.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "worker" {
  name = "${var.project}-order-worker-policy"
  role = aws_iam_role.worker.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadDbSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [var.db_secret_arn]
      },
      {
        Sid    = "WorkTheOrdersQueue"
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes"
        ]
        Resource = [aws_sqs_queue.orders.arn]
      },
      {
        Sid      = "PublishOrderStored"
        Effect   = "Allow"
        Action   = ["events:PutEvents"]
        Resource = [aws_cloudwatch_event_bus.orders.arn]
      }
    ]
  })
}

resource "aws_iam_role" "status" {
  name               = "${var.project}-order-status-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

resource "aws_iam_role_policy_attachment" "status_vpc" {
  role       = aws_iam_role.status.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "status" {
  name = "${var.project}-order-status-policy"
  role = aws_iam_role.status.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadDbSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [var.db_secret_arn]
      }
    ]
  })
}

resource "aws_iam_role_policy" "app_send_orders" {
  name = "${var.project}-app-send-orders"
  role = var.task_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "SendOrders"
        Effect   = "Allow"
        Action   = ["sqs:SendMessage"]
        Resource = [aws_sqs_queue.orders.arn]
      }
    ]
  })
}

resource "aws_lambda_function" "worker" {
  function_name = "${var.project}-order-worker"
  role          = aws_iam_role.worker.arn
  package_type  = "Image"
  image_uri     = var.worker_image_uri
  architectures = ["arm64"]
  timeout       = 30
  memory_size   = 256

  image_config {
    command = ["worker.handler"]
  }

  environment {
    variables = {
      DB_HOST        = var.db_host
      DB_PORT        = tostring(var.db_port)
      DB_NAME        = var.db_name
      DB_USER        = var.db_user
      DB_SECRET_ARN  = var.db_secret_arn
      EVENT_BUS_NAME = aws_cloudwatch_event_bus.orders.name
    }
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.worker.id]
  }

  depends_on = [aws_cloudwatch_log_group.worker]
}

resource "aws_lambda_function" "status" {
  function_name = "${var.project}-order-status"
  role          = aws_iam_role.status.arn
  package_type  = "Image"
  image_uri     = var.worker_image_uri
  architectures = ["arm64"]
  timeout       = 30
  memory_size   = 256

  image_config {
    command = ["worker.status_handler"]
  }

  environment {
    variables = {
      DB_HOST       = var.db_host
      DB_PORT       = tostring(var.db_port)
      DB_NAME       = var.db_name
      DB_USER       = var.db_user
      DB_SECRET_ARN = var.db_secret_arn
    }
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.worker.id]
  }

  depends_on = [aws_cloudwatch_log_group.status]
}

resource "aws_lambda_event_source_mapping" "orders" {
  event_source_arn = aws_sqs_queue.orders.arn
  function_name    = aws_lambda_function.worker.arn
  batch_size       = 1
  enabled          = true
}

resource "aws_cloudwatch_event_bus" "orders" {
  name = "${var.project}-orders"
}

resource "aws_cloudwatch_event_rule" "order_stored" {
  name           = "${var.project}-order-stored"
  event_bus_name = aws_cloudwatch_event_bus.orders.name
  description    = "Start fulfilment when an order is stored"

  event_pattern = jsonencode({
    source        = ["three-tier-app.orders"]
    "detail-type" = ["OrderStored"]
  })
}

resource "aws_iam_role" "events_to_sfn" {
  name = "${var.project}-events-to-sfn-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "events.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "events_to_sfn" {
  name = "${var.project}-events-to-sfn-policy"
  role = aws_iam_role.events_to_sfn.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "StartFulfilment"
        Effect   = "Allow"
        Action   = ["states:StartExecution"]
        Resource = [aws_sfn_state_machine.orders.arn]
      }
    ]
  })
}

resource "aws_cloudwatch_event_target" "orders_sfn" {
  rule           = aws_cloudwatch_event_rule.order_stored.name
  event_bus_name = aws_cloudwatch_event_bus.orders.name
  arn            = aws_sfn_state_machine.orders.arn
  role_arn       = aws_iam_role.events_to_sfn.arn
}

resource "aws_iam_role" "sfn" {
  name = "${var.project}-fulfilment-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "states.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "sfn" {
  name = "${var.project}-fulfilment-policy"
  role = aws_iam_role.sfn.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "InvokeStatusFunction"
        Effect   = "Allow"
        Action   = ["lambda:InvokeFunction"]
        Resource = [aws_lambda_function.status.arn]
      }
    ]
  })
}

resource "aws_sfn_state_machine" "orders" {
  name     = "${var.project}-order-fulfilment"
  role_arn = aws_iam_role.sfn.arn

  definition = jsonencode({
    Comment = "Order fulfilment: an order stored by the worker is confirmed, then completed"
    StartAt = "MarkConfirmed"
    States = {
      MarkConfirmed = {
        Type     = "Task"
        Resource = aws_lambda_function.status.arn
        Parameters = {
          "order_id.$" = "$.detail.order_id"
          status       = "confirmed"
        }
        ResultPath = "$.markConfirmed"
        Retry = [
          {
            ErrorEquals     = ["States.ALL"]
            IntervalSeconds = 2
            MaxAttempts     = 3
            BackoffRate     = 2.0
          }
        ]
        Next = "MarkComplete"
      }
      MarkComplete = {
        Type     = "Task"
        Resource = aws_lambda_function.status.arn
        Parameters = {
          "order_id.$" = "$.detail.order_id"
          status       = "complete"
        }
        Retry = [
          {
            ErrorEquals     = ["States.ALL"]
            IntervalSeconds = 2
            MaxAttempts     = 3
            BackoffRate     = 2.0
          }
        ]
        End = true
      }
    }
  })
}


