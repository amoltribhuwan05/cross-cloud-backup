# ==============================================================================
# AWS S3 Backup Module - Secrets Manager Configuration
# ==============================================================================

# ==============================================================================
# Secret for Azure Credentials
# ==============================================================================

resource "aws_secretsmanager_secret" "azure_credentials" {
  name        = "${var.function_name}-azure-credentials"
  description = "Azure Storage Account connection string for cross-cloud backup"
  
  recovery_window_in_days = 7  # Allow recovery if accidentally deleted
  
  tags = merge(
    var.tags,
    {
      Name    = "${var.function_name}-azure-credentials"
      Purpose = "Azure Storage Credentials"
    }
  )
}

# ==============================================================================
# Secret Version (Placeholder)
# ==============================================================================
# The actual connection string must be added manually after deployment
# This creates the secret structure with a placeholder value

resource "aws_secretsmanager_secret_version" "azure_credentials" {
  secret_id = aws_secretsmanager_secret.azure_credentials.id
  
  secret_string = jsonencode({
    connection_string = "PLACEHOLDER - Update this with actual Azure Storage Account connection string"
    storage_account_name = var.azure_storage_account_name
    container_name = var.azure_container_name
  })
  
  lifecycle {
    ignore_changes = [secret_string]  # Prevent Terraform from overwriting manual updates
  }
}
