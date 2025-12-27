# ==============================================================================
# Azure Blob Storage Module - Main Configuration
# ==============================================================================
# This module creates Azure resources for storing S3 backup data
# ==============================================================================

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.75"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

# ==============================================================================
# Generate Random Suffix for Storage Account Name
# ==============================================================================
# Azure Storage Account names must be globally unique, 3-24 characters,
# lowercase letters and numbers only

resource "random_string" "storage_suffix" {
  length  = 8
  special = false
  upper   = false
  numeric = true
}

# ==============================================================================
# Azure Resource Group
# ==============================================================================

resource "azurerm_resource_group" "backup" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# ==============================================================================
# Azure Storage Account
# ==============================================================================

resource "azurerm_storage_account" "backup" {
  name                     = "${replace(var.resource_group_name, "-", "")}${random_string.storage_suffix.result}"
  resource_group_name      = azurerm_resource_group.backup.name
  location                 = azurerm_resource_group.backup.location
  account_tier             = var.storage_account_tier
  account_replication_type = var.replication_type
  account_kind             = "StorageV2"
  
  # Security Settings
  enable_https_traffic_only       = var.enable_https_only
  min_tls_version                 = var.min_tls_version
  allow_nested_items_to_be_public = false  # Prevent public access
  shared_access_key_enabled       = true   # Required for connection string auth
  
  # Default to Microsoft-managed encryption keys
  # Can be upgraded to customer-managed keys later
  
  # Network Rules - Default to allow (can be restricted later)
  network_rules {
    default_action = "Allow"
    bypass         = ["AzureServices"]
  }
  
  # Blob Properties
  blob_properties {
    # Versioning
    dynamic "versioning" {
      for_each = var.enable_versioning ? [1] : []
      content {
        enabled = true
      }
    }
    
    # Soft Delete for Blobs
    dynamic "delete_retention_policy" {
      for_each = var.enable_soft_delete ? [1] : []
      content {
        days = var.soft_delete_retention_days
      }
    }
    
    # Soft Delete for Containers
    dynamic "container_delete_retention_policy" {
      for_each = var.enable_soft_delete ? [1] : []
      content {
        days = var.soft_delete_retention_days
      }
    }
  }
  
  tags = merge(
    var.tags,
    {
      Purpose = "S3 Cross-Cloud Backup Destination"
    }
  )
  
  lifecycle {
    prevent_destroy = false  # Set to true in production to prevent accidental deletion
  }
}

# ==============================================================================
# Azure Blob Container
# ==============================================================================

resource "azurerm_storage_container" "backup" {
  name                  = var.container_name
  storage_account_name  = azurerm_storage_account.backup.name
  container_access_type = "private"  # No public access - SECURITY REQUIREMENT
  
  depends_on = [
    azurerm_storage_account.backup
  ]
}

# ==============================================================================
# Azure Storage Account Management Policy (Optional)
# ==============================================================================
# Lifecycle management for cost optimization

resource "azurerm_storage_management_policy" "backup_lifecycle" {
  count = var.enable_lifecycle_management ? 1 : 0
  
  storage_account_id = azurerm_storage_account.backup.id
  
  rule {
    name    = "delete-old-backups"
    enabled = true
    
    filters {
      blob_types   = ["blockBlob"]
      prefix_match = [var.container_name]
    }
    
    actions {
      base_blob {
        # Move to cool tier after 30 days
        tier_to_cool_after_days_since_modification_greater_than = 30
        
        # Move to archive tier after 90 days (if retention allows)
        # tier_to_archive_after_days_since_modification_greater_than = 90
        
        # Delete after retention period (if configured)
        # delete_after_days_since_modification_greater_than = 365
      }
      
      # Handle snapshots and versions
      snapshot {
        delete_after_days_since_creation_greater_than = 30
      }
    }
  }
}
