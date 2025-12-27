# Architecture Diagrams and Technical Specifications

## High-Level Architecture

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                              AWS CLOUD                                       │
│                                                                              │
│  ┌─────────────────┐                                                         │
│  │  Existing S3    │                                                         │
│  │    Bucket       │                                                         │
│  │  (Source Data)  │                                                         │
│  └────────┬────────┘                                                         │
│           │                                                                  │
│           │ Read-Only Access (IAM Policy)                                    │
│           │ Actions: s3:GetObject, s3:ListBucket                             │
│           │                                                                  │
│  ┌────────▼──────────────────────────────────────────────────┐               │
│  │              Lambda Function                              │               │
│  │  - Runtime: Python 3.11                                   │               │
│  │  - Memory: 512 MB                                         │               │
│  │  - Timeout: 600s (10 minutes)                             │               │
│  │  - Concurrency: 1 (reserved)                              │               │
│  │                                                           │               │
│  │  Environment Variables:                                   │               │
│  │    - S3_BUCKET_NAME                                       │               │
│  │    - AZURE_STORAGE_ACCOUNT_NAME                           │               │
│  │    - AZURE_CONTAINER_NAME                                 │               │
│  │    - AZURE_SECRET_ARN                                     │               │
│  │    - SYNC_MODE (full/incremental)                         │               │
│  │                                                           │               │
│  │  IAM Role (Least Privilege):                              │               │
│  │    - S3 Read-Only Policy                                  │               │
│  │    - CloudWatch Logs Write                                │               │
│  │    - Secrets Manager Read                                 │               │
│  └───────────────────▲──────────────┬────────────────────────┘               │
│                      │              │                                        │
│                      │              │ Writes logs                            │
│                      │              │                                        │
│  ┌───────────────────┴─────────┐    │                                        │
│  │    EventBridge Rule         │    │                                        │
│  │  Schedule:                  │    │                                        │
│  │  cron(0 */4 * * ? *)        │    │  ┌──────────────────┐                  │
│  │  (Every 4 hours)            │    └─▶│  CloudWatch      │                  │
│  │  State: ENABLED             │       │  Log Group       │                  │
│  │                             │       │  Retention: 7d   │                  │
│  │  Retry Policy:              │       └──────────────────┘                  │
│  │  - Max Age: 1h              │                                             │
│  │  - Max Retries: 2           │        ┌──────────────────┐                 │
│  └─────────────────────────────┘        │ Secrets Manager  │                 │
│                                         │ - Azure Conn Str │                 │
│                                         │ - Encrypted      │                 │
│                                         └──────────────────┘                 │
│                                                                              │
└──────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    │ HTTPS/TLS 1.2
                                    │ Azure SDK API Calls
                                    ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                            AZURE CLOUD                                       │
│                                                                              │
│  ┌─────────────────────────────────────────────────────────────┐             │
│  │            Resource Group                                   │             │
│  │  Name: cross-cloud-backup-production-rg                     │             │
│  │                                                             │             │
│  │  ┌────────────────────────────────────────────────┐         │             │
│  │  │      Storage Account                           │         │             │
│  │  │  - Tier: Standard                              │         │             │
│  │  │  - Replication: LRS                            │         │             │
│  │  │  - Kind: StorageV2                             │         │             │
│  │  │  - HTTPS Only: ✓                               │         │             │
│  │  │  - Min TLS Version: 1.2                        │         │             │
│  │  │  - Public Access: Disabled                     │         │             │
│  │  │  - Encryption: Microsoft-Managed Keys          │         │             │
│  │  │                                                │         │             │
│  │  │  Security Features:                            │         │             │
│  │  │    ✓ Blob Versioning Enabled                   │         │             │
│  │  │    ✓ Soft Delete (7 days)                      │         │             │
│  │  │    ✓ Encryption at Rest                        │         │             │
│  │  │    ✓ Container Soft Delete (7 days)            │         │             │
│  │  │                                                │         │             │
│  │  │  ┌──────────────────────────────────┐          │         │             │
│  │  │  │    Blob Container                │          │         │             │
│  │  │  │  Name: s3-backup                 │          │         │             │
│  │  │  │  Access: Private (No public)     │          │         │             │
│  │  │  │                                  │          │         │             │
│  │  │  │  Stored Objects:                 │          │         │             │
│  │  │  │  - S3 backup data                │          │         │             │
│  │  │  │  - Same structure as S3          │          │         │             │
│  │  │  │  - Metadata preserved            │          │         │             │
│  │  │  └──────────────────────────────────┘          │         │             │
│  │  └────────────────────────────────────────────────┘         │             │
│  └─────────────────────────────────────────────────────────────┘             │
│                                                                              │
└──────────────────────────────────────────────────────────────────────────────┘
```

## Data Flow Sequence

```
1. EventBridge Trigger (Every 4 hours)
   │
   ▼
2. Lambda Function Invoked
   │
   ├──▶ 3. Retrieve Azure credentials from Secrets Manager
   │    └──▶ Decrypt and parse connection string
   │
   ├──▶ 4. List objects in S3 bucket
   │    └──▶ Apply prefix filter (if configured)
   │
   ├──▶ 5. For each object:
   │    │
   │    ├──▶ 6. Check if sync needed (based on sync mode)
   │    │    │  - Full mode: Always sync
   │    │    │  - Incremental: Check LastModified timestamp
   │    │    │
   │    │    ├──▶ If skip: Log and continue
   │    │    │
   │    │    └──▶ If sync:
   │    │         │
   │    │         ├──▶ 7. Download object from S3
   │    │         │    └──▶ Stream to memory (handle large files)
   │    │         │
   │    │         ├──▶ 8. Upload to Azure Blob Storage
   │    │         │    ├──▶ Preserve content type
   │    │         │    └──▶ Overwrite if exists
   │    │         │
   │    │         └──▶ 9. Log success/failure
   │    │
   │    └──▶ 10. Update statistics
   │
   └──▶ 11. Write summary to CloudWatch Logs
        └──▶ Return status code and statistics
```

## Security Architecture

### AWS Security Layers

```
┌─────────────────────────────────────────────────────────────┐
│  1. IAM Role (Lambda Execution Role)                        │
│     - Attached to Lambda function only                      │
│     - No user/service can assume this role                  │
│     - Principle of least privilege                          │
│                                                             │
│  ┌─────────────────────────────────────────────┐            │
│  │  2. S3 Read-Only Policy                     │            │
│  │     Permissions:                            │            │
│  │     - s3:GetObject (specific bucket)        │            │
│  │     - s3:ListBucket (specific bucket)       │            │
│  │     - s3:GetObjectVersion                   │            │
│  │     - s3:GetBucketLocation                  │            │
│  │                                             │            │
│  │     Resources:                              │            │
│  │     - arn:aws:s3:::bucket-name              │            │
│  │     - arn:aws:s3:::bucket-name/*            │            │
│  │       (or with prefix if configured)        │            │
│  │                                             │            │
│  │     NO write permissions                    │            │
│  │     NO delete permissions                   │            │
│  └─────────────────────────────────────────────┘            │
│                                                             │
│  ┌─────────────────────────────────────────────┐            │
│  │  3. CloudWatch Logs Policy                  │            │
│  │     Permissions:                            │            │
│  │     - logs:CreateLogGroup                   │            │
│  │     - logs:CreateLogStream                  │            │
│  │     - logs:PutLogEvents                     │            │
│  │                                             │            │
│  │     Resource:                               │            │
│  │     - Specific log group only               │            │
│  └─────────────────────────────────────────────┘            │
│                                                             │
│  ┌─────────────────────────────────────────────┐            │
│  │  4. Secrets Manager Read Policy             │            │
│  │     Permissions:                            │            │
│  │     - secretsmanager:GetSecretValue         │            │
│  │     - secretsmanager:DescribeSecret         │            │
│  │                                             │            │
│  │     Resource:                               │            │
│  │     - Specific secret ARN only              │            │
│  │                                             │            │
│  │     NO write/update permissions             │            │
│  └─────────────────────────────────────────────┘            │
│                                                             │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  5. Secrets Manager                                         │
│     - Encryption at rest (AWS KMS)                          │
│     - Encryption in transit (TLS)                           │
│     - Secret rotation capability                            │
│     - Recovery window: 7 days                               │
│     - Access logging via CloudTrail                         │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  6. EventBridge                                             │
│     - Only authorized to invoke Lambda                      │
│     - Retry policy for resilience                           │
│     - Execution logging enabled                             │
└─────────────────────────────────────────────────────────────┘
```

### Azure Security Layers

```
┌─────────────────────────────────────────────────────────────┐
│  1. Storage Account Configuration                           │
│     - HTTPS Only: Enforced                                  │
│     - Minimum TLS Version: 1.2                              │
│     - Allow public blob access: Disabled                    │
│     - Shared access key: Enabled (for connection string)    │
│     - Network default action: Allow (can be restricted)     │
│     - Bypass: AzureServices only                            │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  2. Encryption                                              │
│     - Encryption at rest: Enabled (SSE)                     │
│     - Encryption type: Microsoft-managed keys               │
│     - Can upgrade to customer-managed keys (CMK)            │
│     - Encryption in transit: TLS 1.2+                       │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  3. Data Protection                                         │
│     - Blob versioning: Enabled                              │
│     - Soft delete (blobs): 7 days retention                 │
│     - Soft delete (containers): 7 days retention            │
│     - Point-in-time restore capability                      │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│  4. Container Access                                        │
│     - Container access type: Private                        │
│     - No anonymous access                                   │
│     - Authentication required                               │
└─────────────────────────────────────────────────────────────┘
```

## Network Communication

```
┌──────────────┐                            ┌──────────────┐
│   Lambda     │─────── HTTPS/TLS 1.2 ────▶ │  S3 Bucket   │
│   Function   │        (VPC Endpoint       │  (AWS)       │
│              │         or Internet)       │              │
└──────┬───────┘                            └──────────────┘
       │
       │ HTTPS/TLS 1.2
       │ Azure SDK API
       │ (Internet or ExpressRoute)
       │
       ▼
┌──────────────┐
│ Azure Blob   │
│ Storage      │
│ (Public      │
│  Endpoint)   │
└──────────────┘

Security:
- All communication encrypted in transit
- TLS 1.2 minimum
- Certificate validation
- No plain-text credentials
- Connection string stored in Secrets Manager
```

## Resource Naming Convention

```
AWS Resources:
- Lambda Function: {project_name}-{environment}-s3-azure-sync
- IAM Role: {function_name}-role
- IAM Policies: {function_name}-{policy_type}
- CloudWatch Log Group: /aws/lambda/{function_name}
- EventBridge Rule: {function_name}-schedule
- Secrets Manager: {function_name}-azure-credentials

Azure Resources:
- Resource Group: {project_name}-{environment}-rg
- Storage Account: {sanitized_rg_name}{random_8_chars}
- Container: {configurable} (default: s3-backup)

Examples (production environment):
- cross-cloud-backup-production-s3-azure-sync
- cross-cloud-backup-production-rg
- crosscloudbackupproductionrgab12cd34
```

## Cost Optimization Strategies

### Current Implementation
1. Lambda reserved concurrency = 1 (prevents runaway costs)
2. CloudWatch logs retention = 7 days (reduce storage costs)
3. Incremental sync mode available (reduce data transfer)
4. Lambda timeout = 600s (prevent long-running executions)

### Future Enhancements
1. Azure lifecycle policies (move to cool/archive tiers)
2. S3 Intelligent-Tiering for source data
3. Compression before transfer
4. Multi-part uploads for large files
5. Lambda Provisioned Concurrency (if needed for performance)

## Monitoring and Observability

### CloudWatch Metrics (Automatic)
```
Lambda Metrics:
- Invocations
- Errors
- Duration
- Throttles
- ConcurrentExecutions
- IteratorAge

Custom Metrics (in logs):
- Objects synced
- Bytes transferred
- Sync duration
- Error count
- Skip count
```

### CloudWatch Logs Structure
```
/aws/lambda/{function_name}
├── 2024/12/27/[$LATEST]abc123...
│   ├── START RequestId: xyz...
│   ├── [INFO] S3 to Azure Blob Storage Sync - Starting
│   ├── [INFO] Start time: 2024-12-27T13:00:00Z
│   ├── [INFO] S3 Bucket: my-bucket
│   ├── [INFO] Found 150 objects in S3 bucket
│   ├── [INFO] Syncing object: file1.txt (1024 bytes)
│   ├── [INFO] Successfully synced: file1.txt
│   ├── ...
│   ├── [INFO] Sync Completed
│   ├── [INFO] Total objects: 150
│   ├── [INFO] Synced: 150
│   ├── [INFO] Errors: 0
│   └── END RequestId: xyz...
```

### Recommended CloudWatch Alarms
1. Lambda Errors > 0
2. Lambda Duration > 550 seconds (approaching timeout)
3. Lambda Throttles > 0
4. EventBridge FailedInvocations > 0

## Compliance and Auditing

### Audit Trail
```
AWS CloudTrail:
- All API calls logged
- IAM changes tracked
- Lambda invocations recorded
- S3 access logged (if bucket logging enabled)

Azure Activity Log:
- Resource changes logged
- Blob access logged (if diagnostic settings enabled)
- Storage account modifications tracked
```

### Compliance Considerations
- Data sovereignty: Data crosses cloud boundaries
- Encryption: At rest and in transit
- Access control: Least privilege IAM
- Retention: Configurable soft delete periods
- Versioning: Enabled for recovery
- Audit: CloudTrail and Azure Activity Logs

## Disaster Recovery

### RPO (Recovery Point Objective)
- Maximum data loss: 4 hours (sync frequency)
- Can be improved by reducing sync interval

### RTO (Recovery Time Objective)
- Infrastructure recreation: ~5 minutes (Terraform)
- Data recovery: Depends on data volume
- Full restoration: < 1 hour for typical datasets

### Backup Strategy
```
Source: AWS S3 (Primary)
   ↓
   ↓ Sync every 4 hours
   ↓
Destination: Azure Blob (Backup)
   │
   ├─▶ Versioning enabled (point-in-time recovery)
   ├─▶ Soft delete (7 days - accidental deletion protection)
   └─▶ Can be further backed up to Azure Archive tier
```

## Scalability Considerations

### Current Limits
- Lambda timeout: 600 seconds (10 minutes)
- Lambda memory: 512 MB
- Concurrent executions: 1 (reserved)
- Max object size: Limited by Lambda memory (streaming recommended)

### Scaling Recommendations
For larger datasets:
1. Increase Lambda timeout (max 900s)
2. Increase Lambda memory (up to 10 GB)
3. Implement pagination for object listing
4. Use Lambda destinations for workflow orchestration
5. Consider Step Functions for complex workflows
6. Increase concurrent executions (if multiple buckets)

### Performance Estimates
```
Small Dataset (< 1000 objects, < 10 GB):
- Sync time: 2-5 minutes
- Cost: ~$10/month

Medium Dataset (1000-10000 objects, 10-100 GB):
- Sync time: 5-15 minutes
- Cost: ~$50/month

Large Dataset (> 10000 objects, > 100 GB):
- Sync time: 15+ minutes (may require optimization)
- Cost: $100+/month
- Recommendation: Consider AWS DataSync or pagination
```

## Testing Strategy

### Unit Tests (Recommended)
- Test Lambda function locally
- Mock AWS SDK calls
- Mock Azure SDK calls
- Test error handling

### Integration Tests
1. Deploy to dev environment
2. Create test S3 bucket with sample data
3. Trigger Lambda manually
4. Verify data in Azure
5. Check CloudWatch logs

### Production Validation
1. Monitor first few scheduled runs
2. Verify data integrity
3. Check costs
4. Review logs for errors
5. Test recovery procedures

---

This architecture document provides comprehensive technical specifications for the cross-cloud backup solution. For implementation details, see README.md.
