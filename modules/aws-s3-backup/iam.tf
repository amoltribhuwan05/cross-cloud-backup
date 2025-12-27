# ==============================================================================
# AWS S3 Backup Module - IAM Configuration
# ==============================================================================
# This file defines IAM roles and policies with least-privilege access
# ==============================================================================

# ==============================================================================
# Lambda Execution Role
# ==============================================================================

resource "aws_iam_role" "lambda_execution" {
  name        = "${var.function_name}-role"
  description = "Execution role for Lambda function with S3 read-only access"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
  
  tags = merge(
    var.tags,
    {
      Name    = "${var.function_name}-role"
      Purpose = "Lambda S3 to Azure Backup Execution Role"
    }
  )
}

# ==============================================================================
# S3 Read-Only Policy (LEAST PRIVILEGE)
# ==============================================================================

resource "aws_iam_policy" "s3_read_only" {
  name        = "${var.function_name}-s3-readonly"
  description = "Read-only access to specific S3 bucket for backup purposes"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ListBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = var.s3_bucket_arn
      },
      {
        Sid    = "GetObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:GetObjectMetadata"
        ]
        Resource = var.s3_bucket_prefix != "" ? "${var.s3_bucket_arn}/${var.s3_bucket_prefix}/*" : "${var.s3_bucket_arn}/*"
      }
    ]
  })
  
  tags = merge(
    var.tags,
    {
      Name    = "${var.function_name}-s3-readonly"
      Purpose = "S3 Read-Only Access for Backup"
    }
  )
}

# ==============================================================================
# CloudWatch Logs Policy
# ==============================================================================

resource "aws_iam_policy" "cloudwatch_logs" {
  name        = "${var.function_name}-cloudwatch-logs"
  description = "CloudWatch Logs write access for Lambda function"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CreateLogGroup"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup"
        ]
        Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"
      },
      {
        Sid    = "WriteLogStreams"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.function_name}:*"
      }
    ]
  })
  
  tags = merge(
    var.tags,
    {
      Name    = "${var.function_name}-cloudwatch-logs"
      Purpose = "CloudWatch Logs Access"
    }
  )
}

# ==============================================================================
# Secrets Manager Read Policy
# ==============================================================================

resource "aws_iam_policy" "secrets_manager_read" {
  name        = "${var.function_name}-secrets-read"
  description = "Read access to Secrets Manager for Azure credentials"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "GetSecretValue"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = aws_secretsmanager_secret.azure_credentials.arn
      }
    ]
  })
  
  tags = merge(
    var.tags,
    {
      Name    = "${var.function_name}-secrets-read"
      Purpose = "Secrets Manager Read Access"
    }
  )
}

# ==============================================================================
# Attach Policies to Role
# ==============================================================================

resource "aws_iam_role_policy_attachment" "s3_read_only" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.s3_read_only.arn
}

resource "aws_iam_role_policy_attachment" "cloudwatch_logs" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.cloudwatch_logs.arn
}

resource "aws_iam_role_policy_attachment" "secrets_manager_read" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.secrets_manager_read.arn
}

# ==============================================================================
# Lambda Insights Policy (Optional)
# ==============================================================================

resource "aws_iam_role_policy_attachment" "lambda_insights" {
  count = var.enable_lambda_insights ? 1 : 0
  
  role       = aws_iam_role.lambda_execution.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchLambdaInsightsExecutionRolePolicy"
}
