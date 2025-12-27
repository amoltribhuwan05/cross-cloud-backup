"""
AWS Lambda Function: S3 to Azure Blob Storage Sync
====================================================

This Lambda function synchronizes data from an AWS S3 bucket to Azure Blob Storage.
It's designed to run on a schedule (via EventBridge) and implements best practices
for error handling, logging, and security.

Author: DevOps Team
Purpose: Cross-cloud backup solution
"""

import os
import json
import logging
import traceback
from datetime import datetime
from typing import Dict, List, Any, Optional
import boto3
from botocore.exceptions import ClientError
from azure.storage.blob import BlobServiceClient, ContentSettings
from azure.core.exceptions import AzureError

# ==============================================================================
# Configuration & Initialization
# ==============================================================================

# Configure logging
LOG_LEVEL = os.environ.get('LOG_LEVEL', 'INFO')
logger = logging.getLogger()
logger.setLevel(LOG_LEVEL)

# AWS Clients
s3_client = boto3.client('s3')
secrets_client = boto3.client('secretsmanager')

# Environment variables
S3_BUCKET_NAME = os.environ.get('S3_BUCKET_NAME')
S3_BUCKET_PREFIX = os.environ.get('S3_BUCKET_PREFIX', '')
AZURE_STORAGE_ACCOUNT_NAME = os.environ.get('AZURE_STORAGE_ACCOUNT_NAME')
AZURE_CONTAINER_NAME = os.environ.get('AZURE_CONTAINER_NAME')
AZURE_SECRET_ARN = os.environ.get('AZURE_SECRET_ARN')
SYNC_MODE = os.environ.get('SYNC_MODE', 'full')
MAX_CONCURRENT_TRANSFERS = int(os.environ.get('MAX_CONCURRENT_TRANSFERS', '5'))

# ==============================================================================
# Helper Functions
# ==============================================================================

def get_azure_connection_string() -> str:
    """
    Retrieve Azure Storage connection string from AWS Secrets Manager.
    
    Returns:
        str: Azure Storage Account connection string
        
    Raises:
        Exception: If secret retrieval fails
    """
    try:
        logger.info(f"Retrieving Azure credentials from Secrets Manager: {AZURE_SECRET_ARN}")
        
        response = secrets_client.get_secret_value(SecretId=AZURE_SECRET_ARN)
        secret_data = json.loads(response['SecretString'])
        
        connection_string = secret_data.get('connection_string')
        
        if not connection_string or connection_string == "PLACEHOLDER - Update this with actual Azure Storage Account connection string":
            raise ValueError(
                "Azure connection string not configured. "
                "Please update the secret in AWS Secrets Manager with the actual connection string."
            )
        
        logger.info("Successfully retrieved Azure credentials")
        return connection_string
        
    except ClientError as e:
        logger.error(f"Failed to retrieve secret from Secrets Manager: {e}")
        raise
    except json.JSONDecodeError as e:
        logger.error(f"Failed to parse secret JSON: {e}")
        raise
    except Exception as e:
        logger.error(f"Unexpected error retrieving Azure credentials: {e}")
        raise


def list_s3_objects(bucket: str, prefix: str = '') -> List[Dict[str, Any]]:
    """
    List all objects in an S3 bucket with optional prefix.
    
    Args:
        bucket: S3 bucket name
        prefix: Optional prefix to filter objects
        
    Returns:
        List of S3 object metadata dictionaries
    """
    objects = []
    paginator = s3_client.get_paginator('list_objects_v2')
    
    try:
        logger.info(f"Listing objects in S3 bucket: {bucket}, prefix: {prefix or '(none)'}")
        
        for page in paginator.paginate(Bucket=bucket, Prefix=prefix):
            if 'Contents' in page:
                objects.extend(page['Contents'])
        
        logger.info(f"Found {len(objects)} objects in S3 bucket")
        return objects
        
    except ClientError as e:
        logger.error(f"Failed to list S3 objects: {e}")
        raise


def get_blob_metadata(blob_service_client: BlobServiceClient, 
                      container_name: str, 
                      blob_name: str) -> Optional[Dict[str, Any]]:
    """
    Get metadata for an Azure blob.
    
    Args:
        blob_service_client: Azure Blob Service client
        container_name: Azure container name
        blob_name: Blob name
        
    Returns:
        Blob properties dictionary or None if blob doesn't exist
    """
    try:
        blob_client = blob_service_client.get_blob_client(
            container=container_name, 
            blob=blob_name
        )
        
        if blob_client.exists():
            properties = blob_client.get_blob_properties()
            return {
                'name': blob_name,
                'last_modified': properties.last_modified,
                'size': properties.size,
                'etag': properties.etag
            }
        else:
            return None
            
    except AzureError as e:
        logger.debug(f"Blob {blob_name} does not exist or error retrieving metadata: {e}")
        return None


def should_sync_object(s3_object: Dict[str, Any], 
                       azure_blob: Optional[Dict[str, Any]],
                       sync_mode: str) -> bool:
    """
    Determine if an S3 object should be synced to Azure.
    
    Args:
        s3_object: S3 object metadata
        azure_blob: Azure blob metadata (or None if doesn't exist)
        sync_mode: Sync mode ('full' or 'incremental')
        
    Returns:
        True if object should be synced, False otherwise
    """
    if sync_mode == 'full':
        # In full mode, always sync
        return True
    
    if sync_mode == 'incremental':
        # Sync if blob doesn't exist in Azure
        if azure_blob is None:
            logger.debug(f"Object {s3_object['Key']} not found in Azure - will sync")
            return True
        
        # Sync if S3 object is newer than Azure blob
        s3_last_modified = s3_object['LastModified']
        azure_last_modified = azure_blob['last_modified']
        
        # Remove timezone info for comparison (both are UTC)
        if s3_last_modified.replace(tzinfo=None) > azure_last_modified.replace(tzinfo=None):
            logger.debug(
                f"Object {s3_object['Key']} is newer in S3 "
                f"(S3: {s3_last_modified}, Azure: {azure_last_modified}) - will sync"
            )
            return True
        
        logger.debug(f"Object {s3_object['Key']} is up-to-date in Azure - skipping")
        return False
    
    return False


def sync_object_to_azure(s3_object: Dict[str, Any],
                        blob_service_client: BlobServiceClient,
                        container_name: str) -> Dict[str, Any]:
    """
    Sync a single S3 object to Azure Blob Storage.
    
    Args:
        s3_object: S3 object metadata
        blob_service_client: Azure Blob Service client
        container_name: Azure container name
        
    Returns:
        Dictionary with sync result details
    """
    s3_key = s3_object['Key']
    blob_name = s3_key
    
    try:
        logger.info(f"Syncing object: {s3_key} ({s3_object['Size']} bytes)")
        
        # Get S3 object
        response = s3_client.get_object(Bucket=S3_BUCKET_NAME, Key=s3_key)
        s3_data = response['Body'].read()
        
        # Determine content type
        content_type = response.get('ContentType', 'application/octet-stream')
        
        # Upload to Azure
        blob_client = blob_service_client.get_blob_client(
            container=container_name,
            blob=blob_name
        )
        
        content_settings = ContentSettings(content_type=content_type)
        
        blob_client.upload_blob(
            s3_data,
            overwrite=True,
            content_settings=content_settings
        )
        
        logger.info(f"Successfully synced: {s3_key}")
        
        return {
            'status': 'success',
            'key': s3_key,
            'size': s3_object['Size'],
            'message': 'Object synced successfully'
        }
        
    except ClientError as e:
        error_msg = f"S3 error syncing {s3_key}: {str(e)}"
        logger.error(error_msg)
        return {
            'status': 'error',
            'key': s3_key,
            'error': error_msg
        }
        
    except AzureError as e:
        error_msg = f"Azure error syncing {s3_key}: {str(e)}"
        logger.error(error_msg)
        return {
            'status': 'error',
            'key': s3_key,
            'error': error_msg
        }
        
    except Exception as e:
        error_msg = f"Unexpected error syncing {s3_key}: {str(e)}"
        logger.error(error_msg)
        logger.error(traceback.format_exc())
        return {
            'status': 'error',
            'key': s3_key,
            'error': error_msg
        }


# ==============================================================================
# Main Lambda Handler
# ==============================================================================

def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """
    Main Lambda handler function for S3 to Azure sync.
    
    Args:
        event: Lambda event data
        context: Lambda context object
        
    Returns:
        Response dictionary with sync results
    """
    start_time = datetime.utcnow()
    
    logger.info("=" * 80)
    logger.info("S3 to Azure Blob Storage Sync - Starting")
    logger.info("=" * 80)
    logger.info(f"Start time: {start_time.isoformat()}")
    logger.info(f"S3 Bucket: {S3_BUCKET_NAME}")
    logger.info(f"S3 Prefix: {S3_BUCKET_PREFIX or '(none)'}")
    logger.info(f"Azure Storage Account: {AZURE_STORAGE_ACCOUNT_NAME}")
    logger.info(f"Azure Container: {AZURE_CONTAINER_NAME}")
    logger.info(f"Sync Mode: {SYNC_MODE}")
    
    # Statistics
    stats = {
        'total_objects': 0,
        'synced': 0,
        'skipped': 0,
        'errors': 0,
        'total_bytes_synced': 0
    }
    
    errors = []
    
    try:
        # Validate environment variables
        if not all([S3_BUCKET_NAME, AZURE_STORAGE_ACCOUNT_NAME, AZURE_CONTAINER_NAME, AZURE_SECRET_ARN]):
            raise ValueError(
                "Missing required environment variables. "
                "Please ensure S3_BUCKET_NAME, AZURE_STORAGE_ACCOUNT_NAME, "
                "AZURE_CONTAINER_NAME, and AZURE_SECRET_ARN are set."
            )
        
        # Get Azure credentials
        azure_connection_string = get_azure_connection_string()
        
        # Initialize Azure Blob Service Client
        blob_service_client = BlobServiceClient.from_connection_string(azure_connection_string)
        
        # Verify Azure container exists
        container_client = blob_service_client.get_container_client(AZURE_CONTAINER_NAME)
        if not container_client.exists():
            raise ValueError(f"Azure container '{AZURE_CONTAINER_NAME}' does not exist")
        
        logger.info("Successfully connected to Azure Blob Storage")
        
        # List S3 objects
        s3_objects = list_s3_objects(S3_BUCKET_NAME, S3_BUCKET_PREFIX)
        stats['total_objects'] = len(s3_objects)
        
        if stats['total_objects'] == 0:
            logger.warning("No objects found in S3 bucket to sync")
            return {
                'statusCode': 200,
                'body': json.dumps({
                    'message': 'No objects to sync',
                    'statistics': stats
                })
            }
        
        # Sync objects
        for s3_object in s3_objects:
            # Get Azure blob metadata (for incremental sync)
            azure_blob = None
            if SYNC_MODE == 'incremental':
                azure_blob = get_blob_metadata(
                    blob_service_client,
                    AZURE_CONTAINER_NAME,
                    s3_object['Key']
                )
            
            # Determine if object should be synced
            if should_sync_object(s3_object, azure_blob, SYNC_MODE):
                result = sync_object_to_azure(
                    s3_object,
                    blob_service_client,
                    AZURE_CONTAINER_NAME
                )
                
                if result['status'] == 'success':
                    stats['synced'] += 1
                    stats['total_bytes_synced'] += s3_object['Size']
                else:
                    stats['errors'] += 1
                    errors.append(result)
            else:
                stats['skipped'] += 1
        
        # Calculate duration
        end_time = datetime.utcnow()
        duration = (end_time - start_time).total_seconds()
        
        # Log summary
        logger.info("=" * 80)
        logger.info("Sync Completed")
        logger.info("=" * 80)
        logger.info(f"End time: {end_time.isoformat()}")
        logger.info(f"Duration: {duration:.2f} seconds")
        logger.info(f"Total objects: {stats['total_objects']}")
        logger.info(f"Synced: {stats['synced']}")
        logger.info(f"Skipped: {stats['skipped']}")
        logger.info(f"Errors: {stats['errors']}")
        logger.info(f"Total bytes synced: {stats['total_bytes_synced']:,} bytes "
                   f"({stats['total_bytes_synced'] / (1024**2):.2f} MB)")
        
        # Prepare response
        response = {
            'statusCode': 200 if stats['errors'] == 0 else 207,  # 207 = Multi-Status
            'body': json.dumps({
                'message': 'Sync completed',
                'statistics': stats,
                'duration_seconds': duration,
                'errors': errors if errors else None
            }, default=str)
        }
        
        return response
        
    except Exception as e:
        error_msg = f"Fatal error during sync: {str(e)}"
        logger.error(error_msg)
        logger.error(traceback.format_exc())
        
        return {
            'statusCode': 500,
            'body': json.dumps({
                'message': 'Sync failed',
                'error': error_msg,
                'statistics': stats
            })
        }
