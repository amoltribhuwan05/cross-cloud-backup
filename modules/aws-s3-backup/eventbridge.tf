# ==============================================================================
# AWS S3 Backup Module - EventBridge Configuration
# ==============================================================================
# This file defines the EventBridge rule for scheduled Lambda invocations
# ==============================================================================

# ==============================================================================
# EventBridge Rule for Schedule
# ==============================================================================

resource "aws_cloudwatch_event_rule" "backup_schedule" {
  name                = "${var.function_name}-schedule"
  description         = "Trigger Lambda function to sync S3 to Azure Blob Storage"
  schedule_expression = var.schedule_expression
  state               = var.schedule_enabled ? "ENABLED" : "DISABLED"
  
  tags = merge(
    var.tags,
    {
      Name    = "${var.function_name}-schedule"
      Purpose = "Backup Schedule Trigger"
    }
  )
}

# ==============================================================================
# EventBridge Target (Lambda Function)
# ==============================================================================

resource "aws_cloudwatch_event_target" "lambda" {
  rule      = aws_cloudwatch_event_rule.backup_schedule.name
  target_id = "${var.function_name}-target"
  arn       = aws_lambda_function.s3_to_azure_sync.arn
  
  # Retry policy
  retry_policy {
    maximum_event_age       = 3600  # 1 hour
    maximum_retry_attempts  = 2
  }
  
  # Dead letter queue (optional - could be added for production)
  # dead_letter_config {
  #   arn = aws_sqs_queue.dlq.arn
  # }
}

# ==============================================================================
# Lambda Permission for EventBridge
# ==============================================================================

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.s3_to_azure_sync.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.backup_schedule.arn
}
