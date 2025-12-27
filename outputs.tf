# ==============================================================================
# AWS Outputs
# ==============================================================================

output "aws_lambda_function_name" {
  description = "Name of the Lambda function performing S3 to Azure sync"
  value       = module.aws_backup.lambda_function_name
}

output "aws_lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = module.aws_backup.lambda_function_arn
}

output "aws_lambda_role_arn" {
  description = "ARN of the IAM role used by Lambda function"
  value       = module.aws_backup.lambda_role_arn
}

output "aws_eventbridge_rule_name" {
  description = "Name of the EventBridge rule for scheduled backups"
  value       = module.aws_backup.eventbridge_rule_name
}

output "aws_eventbridge_schedule" {
  description = "Schedule expression for EventBridge rule"
  value       = module.aws_backup.eventbridge_schedule
}

output "aws_cloudwatch_log_group" {
  description = "CloudWatch Log Group name for Lambda logs"
  value       = module.aws_backup.cloudwatch_log_group_name
}

output "aws_secrets_manager_secret_name" {
  description = "Name of the Secrets Manager secret storing Azure credentials"
  value       = module.aws_backup.secrets_manager_secret_name
}

# ==============================================================================
# Azure Outputs
# ==============================================================================

output "azure_resource_group_name" {
  description = "Name of the Azure Resource Group"
  value       = module.azure_storage.resource_group_name
}

output "azure_storage_account_name" {
  description = "Name of the Azure Storage Account"
  value       = module.azure_storage.storage_account_name
}

output "azure_storage_account_primary_endpoint" {
  description = "Primary blob service endpoint of the storage account"
  value       = module.azure_storage.storage_account_primary_blob_endpoint
}

output "azure_blob_container_name" {
  description = "Name of the Azure Blob Container"
  value       = module.azure_storage.blob_container_name
}

output "azure_storage_account_id" {
  description = "Resource ID of the Azure Storage Account"
  value       = module.azure_storage.storage_account_id
}

# ==============================================================================
# Configuration Outputs
# ==============================================================================

output "source_s3_bucket" {
  description = "Source S3 bucket name being backed up"
  value       = var.existing_s3_bucket_name
}

output "backup_schedule" {
  description = "Configured backup schedule"
  value       = var.backup_schedule_expression
}

output "backup_enabled" {
  description = "Whether the backup schedule is enabled"
  value       = var.enable_backup_schedule
}

# ==============================================================================
# Instructions for Next Steps
# ==============================================================================

output "next_steps" {
  description = "Instructions for completing the setup"
  value = <<-EOT
  
  ╔════════════════════════════════════════════════════════════════════════════╗
  ║                     DEPLOYMENT SUCCESSFUL!                                  ║
  ╚════════════════════════════════════════════════════════════════════════════╝
  
  📋 Next Steps:
  
  1️⃣  Store Azure Connection String in AWS Secrets Manager:
  
     Run this command in Azure CLI to get the connection string:
     
     az storage account show-connection-string \
       --name ${module.azure_storage.storage_account_name} \
       --resource-group ${module.azure_storage.resource_group_name} \
       --output tsv
     
     Then store it in AWS Secrets Manager:
     
     aws secretsmanager put-secret-value \
       --secret-id ${module.aws_backup.secrets_manager_secret_name} \
       --secret-string '{"connection_string":"YOUR_CONNECTION_STRING_HERE"}' \
       --region ${var.aws_region}
  
  2️⃣  Test the Lambda Function:
  
     aws lambda invoke \
       --function-name ${module.aws_backup.lambda_function_name} \
       --region ${var.aws_region} \
       --log-type Tail \
       output.json
     
     cat output.json
  
  3️⃣  Monitor CloudWatch Logs:
  
     aws logs tail /aws/lambda/${module.aws_backup.lambda_function_name} --follow
  
  4️⃣  Verify Backup in Azure:
  
     az storage blob list \
       --account-name ${module.azure_storage.storage_account_name} \
       --container-name ${module.azure_storage.blob_container_name} \
       --output table
  
  📊 Configuration Summary:
  
     • Source:       s3://${var.existing_s3_bucket_name}
     • Destination:  ${module.azure_storage.storage_account_primary_blob_endpoint}${module.azure_storage.blob_container_name}
     • Schedule:     ${var.backup_schedule_expression}
     • Enabled:      ${var.enable_backup_schedule}
     • Lambda ARN:   ${module.aws_backup.lambda_function_arn}
  
  🔒 Security:
  
     • IAM Role with least-privilege S3 read-only access ✓
     • Azure credentials stored securely in Secrets Manager ✓
     • Azure Blob Storage with private access ✓
     • Encryption at rest enabled on Azure ✓
     • HTTPS enforced on all connections ✓
  
  📚 Documentation:
  
     See README.md for detailed architecture, troubleshooting, and maintenance guide.
  
  EOT
}
