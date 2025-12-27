# ==============================================================================
# Provider Configuration
# ==============================================================================

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge(
      {
        Project     = var.project_name
        Environment = var.environment
        ManagedBy   = "Terraform"
        Purpose     = "Cross-Cloud Backup S3 to Azure"
      },
      var.tags
    )
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }

    storage_account {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# ==============================================================================
# Local Variables
# ==============================================================================

locals {
  # Naming conventions
  resource_prefix = "${var.project_name}-${var.environment}"
  
  # Azure Resource Group name (use variable or generate)
  azure_rg_name = var.azure_resource_group_name != "" ? var.azure_resource_group_name : "${local.resource_prefix}-rg"
  
  # Lambda function name (use variable or generate)
  lambda_name = var.lambda_function_name != "" ? var.lambda_function_name : "${local.resource_prefix}-s3-azure-sync"
  
  # Common tags
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    },
    var.tags
  )
}

# ==============================================================================
# Data Sources
# ==============================================================================

# Get AWS account information
data "aws_caller_identity" "current" {}

# Get AWS region information
data "aws_region" "current" {}

# Verify the existing S3 bucket exists
data "aws_s3_bucket" "existing" {
  bucket = var.existing_s3_bucket_name
}

# ==============================================================================
# Azure Blob Storage Module
# ==============================================================================

module "azure_storage" {
  source = "./modules/azure-blob-storage"

  # Resource naming
  resource_group_name  = local.azure_rg_name
  location             = var.azure_location
  storage_account_tier = var.azure_storage_account_tier
  replication_type     = var.azure_storage_account_replication_type
  
  # Container configuration
  container_name = var.azure_blob_container_name
  
  # Security settings
  enable_https_only        = true
  min_tls_version          = "TLS1_2"
  enable_blob_encryption   = true
  enable_versioning        = var.enable_azure_blob_versioning
  enable_soft_delete       = var.enable_azure_blob_soft_delete
  soft_delete_retention_days = var.azure_blob_soft_delete_retention_days
  
  # Tags
  tags = local.common_tags
}

# ==============================================================================
# AWS Backup Module
# ==============================================================================

module "aws_backup" {
  source = "./modules/aws-s3-backup"

  # Resource naming
  function_name = local.lambda_name
  
  # S3 configuration
  s3_bucket_name   = var.existing_s3_bucket_name
  s3_bucket_arn    = data.aws_s3_bucket.existing.arn
  s3_bucket_prefix = var.s3_bucket_prefix
  
  # Lambda configuration
  lambda_runtime                       = var.lambda_runtime
  lambda_timeout                       = var.lambda_timeout
  lambda_memory_size                   = var.lambda_memory_size
  lambda_reserved_concurrent_executions = var.lambda_reserved_concurrent_executions
  
  # EventBridge schedule
  schedule_expression = var.backup_schedule_expression
  schedule_enabled    = var.enable_backup_schedule
  
  # CloudWatch logs
  log_retention_days = var.cloudwatch_log_retention_days
  
  # Lambda Insights
  enable_lambda_insights = var.enable_lambda_insights
  
  # Sync configuration
  sync_mode                = var.sync_mode
  max_concurrent_transfers = var.max_concurrent_transfers
  
  # Azure configuration (for Lambda environment variables)
  azure_storage_account_name = module.azure_storage.storage_account_name
  azure_container_name       = module.azure_storage.blob_container_name
  
  # Tags
  tags = local.common_tags
  
  # Dependencies
  depends_on = [
    module.azure_storage
  ]
}
