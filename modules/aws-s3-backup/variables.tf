# ==============================================================================
# AWS S3 Backup Module - Variables
# ==============================================================================

variable "function_name" {
  description = "Name of the Lambda function"
  type        = string
}

variable "s3_bucket_name" {
  description = "Name of the existing S3 bucket to backup"
  type        = string
}

variable "s3_bucket_arn" {
  description = "ARN of the existing S3 bucket"
  type        = string
}

variable "s3_bucket_prefix" {
  description = "Optional prefix to sync only specific folder"
  type        = string
  default     = ""
}

variable "lambda_runtime" {
  description = "Lambda runtime version"
  type        = string
  default     = "python3.11"
}

variable "lambda_timeout" {
  description = "Lambda timeout in seconds"
  type        = number
  default     = 600
}

variable "lambda_memory_size" {
  description = "Lambda memory size in MB"
  type        = number
  default     = 512
}

variable "lambda_reserved_concurrent_executions" {
  description = "Reserved concurrent executions"
  type        = number
  default     = 1
}

variable "schedule_expression" {
  description = "EventBridge schedule expression"
  type        = string
  default     = "cron(0 */4 * * ? *)"
}

variable "schedule_enabled" {
  description = "Enable the EventBridge schedule"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
}

variable "enable_lambda_insights" {
  description = "Enable Lambda Insights"
  type        = bool
  default     = false
}

variable "sync_mode" {
  description = "Sync mode: full or incremental"
  type        = string
  default     = "full"
}

variable "max_concurrent_transfers" {
  description = "Maximum concurrent file transfers"
  type        = number
  default     = 5
}

variable "azure_storage_account_name" {
  description = "Azure Storage Account name"
  type        = string
}

variable "azure_container_name" {
  description = "Azure Blob Container name"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
