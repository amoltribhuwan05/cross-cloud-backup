# ==============================================================================
# Azure Blob Storage Module - Outputs
# ==============================================================================

output "resource_group_name" {
  description = "Name of the Azure Resource Group"
  value       = azurerm_resource_group.backup.name
}

output "resource_group_id" {
  description = "ID of the Azure Resource Group"
  value       = azurerm_resource_group.backup.id
}

output "storage_account_name" {
  description = "Name of the Storage Account"
  value       = azurerm_storage_account.backup.name
}

output "storage_account_id" {
  description = "ID of the Storage Account"
  value       = azurerm_storage_account.backup.id
}

output "storage_account_primary_blob_endpoint" {
  description = "Primary blob service endpoint"
  value       = azurerm_storage_account.backup.primary_blob_endpoint
}

output "storage_account_primary_connection_string" {
  description = "Primary connection string for Storage Account"
  value       = azurerm_storage_account.backup.primary_connection_string
  sensitive   = true
}

output "blob_container_name" {
  description = "Name of the Blob Container"
  value       = azurerm_storage_container.backup.name
}

output "blob_container_id" {
  description = "ID of the Blob Container"
  value       = azurerm_storage_container.backup.id
}
