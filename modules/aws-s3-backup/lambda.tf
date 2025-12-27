# ==============================================================================
# AWS S3 Backup Module - Lambda Function Configuration
# ==============================================================================

# ==============================================================================
# CloudWatch Log Group
# ==============================================================================

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = var.log_retention_days
  
  tags = merge(
    var.tags,
    {
      Name    = "${var.function_name}-logs"
      Purpose = "Lambda Function Logs"
    }
  )
}

# ==============================================================================
# Package Lambda Function Code
# ==============================================================================

data "archive_file" "lambda_package" {
  type        = "zip"
  source_dir  = "${path.root}/lambda"
  output_path = "${path.module}/lambda_function.zip"
  
  excludes = [
    "__pycache__",
    "*.pyc",
    ".pytest_cache",
    "tests"
  ]
}

# ==============================================================================
# Lambda Function
# ==============================================================================

resource "aws_lambda_function" "s3_to_azure_sync" {
  function_name = var.function_name
  description   = "Sync data from S3 bucket to Azure Blob Storage"
  role          = aws_iam_role.lambda_execution.arn
  
  # Code configuration
  filename         = data.archive_file.lambda_package.output_path
  source_code_hash = data.archive_file.lambda_package.output_base64sha256
  handler          = "s3_to_azure_sync.lambda_handler"
  runtime          = var.lambda_runtime
  
  # Resource configuration
  timeout     = var.lambda_timeout
  memory_size = var.lambda_memory_size
  
  # Concurrency
  reserved_concurrent_executions = var.lambda_reserved_concurrent_executions
  
  # Environment variables
  environment {
    variables = {
      S3_BUCKET_NAME              = var.s3_bucket_name
      S3_BUCKET_PREFIX            = var.s3_bucket_prefix
      AZURE_STORAGE_ACCOUNT_NAME  = var.azure_storage_account_name
      AZURE_CONTAINER_NAME        = var.azure_container_name
      AZURE_SECRET_ARN            = aws_secretsmanager_secret.azure_credentials.arn
      SYNC_MODE                   = var.sync_mode
      MAX_CONCURRENT_TRANSFERS    = tostring(var.max_concurrent_transfers)
      LOG_LEVEL                   = "INFO"
    }
  }
  
  # Lambda Insights (optional)
  dynamic "layers" {
    for_each = var.enable_lambda_insights ? [1] : []
    content {
      # Lambda Insights extension layer ARN (varies by region)
      # Format: arn:aws:lambda:<region>:580247275435:layer:LambdaInsightsExtension:<version>
    }
  }
  
  tags = merge(
    var.tags,
    {
      Name    = var.function_name
      Purpose = "S3 to Azure Backup Sync"
    }
  )
  
  depends_on = [
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy_attachment.s3_read_only,
    aws_iam_role_policy_attachment.cloudwatch_logs,
    aws_iam_role_policy_attachment.secrets_manager_read
  ]
}
