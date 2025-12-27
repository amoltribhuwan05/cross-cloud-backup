# ==============================================================================
# General Variables
# ==============================================================================

variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
  default     = "cross-cloud-backup"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "Project name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment name (dev, staging, production)"
  type        = string
  default     = "production"

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "Environment must be one of: dev, staging, production."
  }
}

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# AWS Variables
# ==============================================================================

variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]{1}$", var.aws_region))
    error_message = "AWS region must be a valid region identifier (e.g., us-east-1)."
  }
}

variable "existing_s3_bucket_name" {
  description = "Name of the existing S3 bucket to use as backup source (DO NOT create new bucket)"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*[a-z0-9]$", var.existing_s3_bucket_name))
    error_message = "S3 bucket name must be valid: lowercase letters, numbers, hyphens, start and end with letter/number."
  }
}

variable "s3_bucket_prefix" {
  description = "Optional prefix to sync only specific folder from S3 bucket (leave empty for entire bucket)"
  type        = string
  default     = ""
}

# ==============================================================================
# Azure Variables
# ==============================================================================

variable "azure_location" {
  description = "Azure region where resources will be created"
  type        = string
  default     = "East US"
}

variable "azure_resource_group_name" {
  description = "Name of the Azure Resource Group (will be created)"
  type        = string
  default     = ""

  validation {
    condition     = var.azure_resource_group_name == "" || can(regex("^[a-zA-Z0-9-_()]+$", var.azure_resource_group_name))
    error_message = "Azure resource group name must contain only alphanumeric characters, hyphens, underscores, and parentheses."
  }
}

variable "azure_storage_account_tier" {
  description = "Azure Storage Account tier (Standard or Premium)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.azure_storage_account_tier)
    error_message = "Storage account tier must be either Standard or Premium."
  }
}

variable "azure_storage_account_replication_type" {
  description = "Azure Storage Account replication type"
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"], var.azure_storage_account_replication_type)
    error_message = "Replication type must be one of: LRS, GRS, RAGRS, ZRS, GZRS, RAGZRS."
  }
}

variable "azure_blob_container_name" {
  description = "Name of the Azure Blob Container for backups"
  type        = string
  default     = "s3-backup"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.azure_blob_container_name))
    error_message = "Container name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "enable_azure_blob_versioning" {
  description = "Enable versioning for Azure Blob Storage"
  type        = bool
  default     = true
}

variable "enable_azure_blob_soft_delete" {
  description = "Enable soft delete for Azure Blob Storage"
  type        = bool
  default     = true
}

variable "azure_blob_soft_delete_retention_days" {
  description = "Number of days to retain soft-deleted blobs"
  type        = number
  default     = 7

  validation {
    condition     = var.azure_blob_soft_delete_retention_days >= 1 && var.azure_blob_soft_delete_retention_days <= 365
    error_message = "Soft delete retention days must be between 1 and 365."
  }
}

# ==============================================================================
# Lambda Configuration
# ==============================================================================

variable "lambda_function_name" {
  description = "Name of the Lambda function"
  type        = string
  default     = ""

  validation {
    condition     = var.lambda_function_name == "" || can(regex("^[a-zA-Z0-9-_]+$", var.lambda_function_name))
    error_message = "Lambda function name must contain only alphanumeric characters, hyphens, and underscores."
  }
}

variable "lambda_runtime" {
  description = "Lambda function runtime"
  type        = string
  default     = "python3.11"

  validation {
    condition     = can(regex("^python3\\.(9|10|11|12)$", var.lambda_runtime))
    error_message = "Lambda runtime must be a valid Python 3 runtime (python3.9 to python3.12)."
  }
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds (max 900)"
  type        = number
  default     = 600

  validation {
    condition     = var.lambda_timeout >= 60 && var.lambda_timeout <= 900
    error_message = "Lambda timeout must be between 60 and 900 seconds."
  }
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 512

  validation {
    condition     = var.lambda_memory_size >= 128 && var.lambda_memory_size <= 10240
    error_message = "Lambda memory size must be between 128 and 10240 MB."
  }
}

variable "lambda_reserved_concurrent_executions" {
  description = "Reserved concurrent executions for Lambda function (0 = unreserved, -1 = disable)"
  type        = number
  default     = 1

  validation {
    condition     = var.lambda_reserved_concurrent_executions >= -1
    error_message = "Reserved concurrent executions must be -1 or greater."
  }
}

# ==============================================================================
# Backup Schedule Configuration
# ==============================================================================

variable "backup_schedule_expression" {
  description = "EventBridge schedule expression for backup frequency (cron or rate)"
  type        = string
  default     = "cron(0 */4 * * ? *)"

  validation {
    condition     = can(regex("^(cron|rate)\\(.+\\)$", var.backup_schedule_expression))
    error_message = "Schedule expression must be a valid cron or rate expression."
  }
}

variable "enable_backup_schedule" {
  description = "Enable or disable the backup schedule"
  type        = bool
  default     = true
}

# ==============================================================================
# Monitoring and Logging
# ==============================================================================

variable "cloudwatch_log_retention_days" {
  description = "Number of days to retain CloudWatch logs"
  type        = number
  default     = 7

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653], var.cloudwatch_log_retention_days)
    error_message = "Log retention days must be a valid CloudWatch retention period."
  }
}

variable "enable_lambda_insights" {
  description = "Enable Lambda Insights for enhanced monitoring"
  type        = bool
  default     = false
}

# ==============================================================================
# Advanced Configuration
# ==============================================================================

variable "sync_mode" {
  description = "Sync mode: 'full' (sync all objects) or 'incremental' (sync only new/modified)"
  type        = string
  default     = "full"

  validation {
    condition     = contains(["full", "incremental"], var.sync_mode)
    error_message = "Sync mode must be either 'full' or 'incremental'."
  }
}

variable "max_concurrent_transfers" {
  description = "Maximum number of concurrent file transfers in Lambda"
  type        = number
  default     = 5

  validation {
    condition     = var.max_concurrent_transfers >= 1 && var.max_concurrent_transfers <= 20
    error_message = "Max concurrent transfers must be between 1 and 20."
  }
}

variable "enable_transfer_acceleration" {
  description = "Enable S3 Transfer Acceleration (requires bucket configuration)"
  type        = bool
  default     = false
}
