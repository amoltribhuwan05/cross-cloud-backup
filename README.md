# Cross-Cloud Backup: AWS S3 to Azure Blob Storage

## Overview

This solution implements an automated, secure, and reliable cross-cloud backup system that synchronizes data from an existing AWS S3 bucket to Azure Blob Storage every 4 hours.

## Architecture

### Components

1. **AWS Resources**
   - **Existing S3 Bucket**: Source data storage (using existing bucket, no new bucket creation)
   - **IAM Role**: Lambda execution role with read-only S3 access (least-privilege)
   - **IAM Policy**: Custom policy granting minimal required permissions
   - **Lambda Function**: Python-based sync function to transfer data from S3 to Azure Blob
   - **EventBridge Rule**: Scheduled trigger (every 4 hours using cron expression)
   - **CloudWatch Logs**: Lambda execution logs for monitoring and debugging
   - **Secrets Manager**: Secure storage for Azure credentials

2. **Azure Resources**
   - **Resource Group**: Logical container for Azure resources
   - **Storage Account**: Azure storage service with secure configuration
   - **Blob Container**: Destination container for backed-up data
   - **Private Endpoint** (optional): For enhanced network security
   - **Encryption**: Enabled at rest using Microsoft-managed keys

### Data Flow

```
┌─────────────────┐
│   AWS S3        │
│  (Source)       │
└────────┬────────┘
         │
         │ Read (ListBucket, GetObject)
         │
┌────────▼────────┐       ┌──────────────────┐
│  Lambda         │◄──────│  EventBridge     │
│  Function       │       │  (Every 4 hours) │
└────────┬────────┘       └──────────────────┘
         │
         │ Write (Upload)
         │
┌────────▼────────┐
│  Azure Blob     │
│  (Destination)  │
└─────────────────┘
```

## Backup Mechanism

### Approach: AWS Lambda with EventBridge Scheduler

**Why Lambda?**
- ✅ Serverless (no infrastructure management)
- ✅ Cost-effective (pay only for execution time)
- ✅ Highly scalable
- ✅ Native AWS integration
- ✅ Easy to monitor via CloudWatch
- ✅ No impact on existing S3 bucket operations

**Sync Logic:**
1. Lambda function is triggered by EventBridge every 4 hours
2. Function authenticates to both AWS (via IAM role) and Azure (via credentials from Secrets Manager)
3. Lists all objects in the source S3 bucket
4. For each object:
   - Compares metadata (LastModified) with Azure Blob
   - Downloads from S3 (streaming to minimize memory usage)
   - Uploads to Azure Blob Storage
   - Handles errors with retry logic
5. Logs all operations to CloudWatch for auditing

**Alternative Approaches Considered:**
- **AWS DataSync**: More suitable for one-time migrations; Lambda is better for recurring scheduled syncs
- **EC2 Instance**: Would require constant running costs and maintenance
- **Azure VM**: Cross-cloud complexity, higher costs
- **Third-party tools**: Additional cost and dependency management

## Scheduling

### EventBridge Cron Expression
```
cron(0 */4 * * ? *)
```

**Explanation:**
- Runs at minute 0 of every 4th hour
- Execution times: 00:00, 04:00, 08:00, 12:00, 16:00, 20:00 UTC
- Reliable, managed service with automatic retries

## Security Best Practices

### AWS Security
1. **IAM Least Privilege**:
   - Lambda role has ONLY read access to specific S3 bucket
   - Actions: `s3:GetObject`, `s3:ListBucket`
   - Resource-specific ARN restrictions
   
2. **No Hardcoded Credentials**:
   - Azure connection string stored in AWS Secrets Manager
   - Lambda retrieves credentials at runtime
   - Encrypted in transit and at rest

3. **CloudWatch Logging**:
   - All Lambda executions logged
   - Retention period: 7 days (configurable)
   - Enables audit trail and debugging

### Azure Security
1. **Private Access**:
   - Blob container not publicly accessible
   - `public_access` set to `None`
   - Network rules can be configured for additional restriction

2. **Encryption at Rest**:
   - Azure Storage Service Encryption (SSE) enabled by default
   - Uses Microsoft-managed keys (can be upgraded to customer-managed keys)

3. **HTTPS Only**:
   - Storage account enforces HTTPS for all connections
   - TLS 1.2 minimum version

4. **Soft Delete** (optional):
   - Can be enabled for blob recovery
   - Protects against accidental deletions

## Terraform Structure

```
terraform-files/
├── README.md                    # This file
├── main.tf                      # Root module configuration
├── variables.tf                 # Input variable definitions
├── outputs.tf                   # Output definitions
├── terraform.tfvars.example     # Example variable values
├── versions.tf                  # Provider version constraints
│
├── modules/
│   ├── aws-s3-backup/          # AWS resources module
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── iam.tf              # IAM roles and policies
│   │   ├── lambda.tf           # Lambda function config
│   │   ├── eventbridge.tf      # Scheduling configuration
│   │   └── secrets.tf          # Secrets Manager
│   │
│   └── azure-blob-storage/     # Azure resources module
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
│
└── lambda/
    ├── s3_to_azure_sync.py     # Lambda function code
    └── requirements.txt         # Python dependencies
```

## Required Secrets and Credentials

> **⚠️ IMPORTANT:** This solution requires proper credential management. **NO credentials should be hardcoded in code or configuration files.**

### 1. AWS Credentials (for Terraform Deployment)

Terraform needs AWS credentials to create resources. Use **one** of these methods:

#### Option A: AWS CLI Configuration (Recommended)
```bash
aws configure
# Enter your AWS Access Key ID
# Enter your AWS Secret Access Key
# Enter default region (e.g., us-east-1)
```

#### Option B: Environment Variables
```bash
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="us-east-1"
```

#### Option C: AWS IAM Role (for EC2/Cloud Shell)
- If running from EC2 or AWS Cloud Shell, attach an IAM role with appropriate permissions

**Required AWS Permissions:**
- IAM: Create roles, policies, attach policies
- Lambda: Create functions, update function code
- EventBridge: Create rules, targets
- Secrets Manager: Create secrets, put secret values
- CloudWatch: Create log groups
- S3: Read access to existing bucket

### 2. Azure Credentials (for Terraform Deployment)

Terraform needs Azure credentials to create resources. Use **one** of these methods:

#### Option A: Azure CLI Login (Recommended)
```bash
az login
# Follow browser authentication flow
az account set --subscription "your-subscription-id"
```

#### Option B: Service Principal (for CI/CD)
```bash
# Create service principal
az ad sp create-for-rbac --name "terraform-sp" --role="Contributor" \
  --scopes="/subscriptions/YOUR_SUBSCRIPTION_ID"

# Set environment variables
export ARM_CLIENT_ID="service-principal-app-id"
export ARM_CLIENT_SECRET="service-principal-password"
export ARM_SUBSCRIPTION_ID="your-subscription-id"
export ARM_TENANT_ID="your-tenant-id"
```

**Required Azure Permissions:**
- Create Resource Groups
- Create Storage Accounts
- Create Blob Containers
- Manage Storage Account keys

### 3. Azure Storage Connection String (for Lambda Runtime)

**This is the ONLY secret that needs to be manually configured after deployment.**

#### Step 1: Deploy Infrastructure First
```bash
terraform apply
# This creates the Azure Storage Account
```

#### Step 2: Retrieve Azure Connection String

**Method A: Using Azure CLI**
```bash
az storage account show-connection-string \
  --name <storage-account-name> \
  --resource-group <resource-group-name> \
  --output tsv
```

**Method B: Using Azure Portal**
1. Navigate to Azure Portal → Storage Accounts
2. Select your storage account
3. Go to "Access keys" under Security + networking
4. Copy "Connection string" from key1 or key2

**Example Connection String Format:**
```
DefaultEndpointsProtocol=https;
AccountName=yourstorageaccount;
AccountKey=base64encodedkey==;
EndpointSuffix=core.windows.net
```

#### Step 3: Store in AWS Secrets Manager

**CRITICAL:** Store the connection string in AWS Secrets Manager (Terraform creates the secret placeholder)

```bash
# Get the secret name from Terraform output
SECRET_NAME=$(terraform output -raw aws_secrets_manager_secret_name)

# Store the Azure connection string
aws secretsmanager put-secret-value \
  --secret-id "$SECRET_NAME" \
  --secret-string "{\"connection_string\":\"YOUR_AZURE_CONNECTION_STRING_HERE\"}" \
  --region us-east-1
```

**Or manually via AWS Console:**
1. Go to AWS Secrets Manager
2. Find secret: `<function-name>-azure-credentials`
3. Click "Retrieve secret value"
4. Click "Edit"
5. Replace the placeholder JSON with:
   ```json
   {
     "connection_string": "DefaultEndpointsProtocol=https;AccountName=...;AccountKey=...;EndpointSuffix=core.windows.net"
   }
   ```
6. Save

### 4. Existing S3 Bucket Name

You need to provide the name of your **existing** S3 bucket in `terraform.tfvars`:

```hcl
existing_s3_bucket_name = "your-existing-bucket-name"
```

**Note:** This bucket should already exist. Terraform will NOT create it.

### Security Best Practices for Credentials

✅ **DO:**
- Use AWS CLI or environment variables for AWS credentials
- Use Azure CLI or service principal for Azure credentials
- Store Azure connection string in AWS Secrets Manager
- Rotate credentials every 90 days
- Use IAM roles when possible (EC2, ECS, Lambda)
- Enable MFA on AWS and Azure accounts
- Use least-privilege access

❌ **DON'T:**
- Never commit credentials to Git
- Never hardcode credentials in `.tf` files
- Never hardcode credentials in Python code
- Never share credentials via email or chat
- Never use root account credentials
- Never commit `terraform.tfvars` (it's in `.gitignore`)

### Credentials Checklist

Before deployment, ensure you have:

- [ ] AWS credentials configured (CLI or environment variables)
- [ ] Azure credentials configured (CLI or service principal)
- [ ] Existing S3 bucket name identified
- [ ] Azure subscription ID available
- [ ] Secrets Manager secret name noted (from Terraform output)
- [ ] Azure connection string ready to configure (after deployment)

---

## Prerequisites

1. **AWS Account** with:
   - Existing S3 bucket with data
   - Permissions to create IAM roles, Lambda functions, EventBridge rules
   - AWS CLI configured (optional, for testing)

2. **Azure Account** with:
   - Active subscription
   - Permissions to create Resource Groups and Storage Accounts

3. **Terraform**:
   - Version >= 1.5.0
   - AWS Provider >= 5.0
   - Azure Provider >= 3.75.0

4. **Tools**:
   - Python 3.11 (for Lambda runtime)
   - zip utility (for Lambda deployment package)
   - AWS CLI (recommended)
   - Azure CLI (recommended)

## Deployment Instructions

### Step 1: Configure Variables

1. Copy the example variables file:
```bash
cp terraform.tfvars.example terraform.tfvars
```

2. Edit `terraform.tfvars` with your values:
```hcl
# AWS Configuration
aws_region            = "us-east-1"
existing_s3_bucket    = "your-existing-s3-bucket-name"
environment           = "production"

# Azure Configuration
azure_location        = "East US"
azure_subscription_id = "your-azure-subscription-id"

# Backup Configuration
backup_schedule_cron  = "cron(0 */4 * * ? *)"  # Every 4 hours
```

### Step 2: Initialize Terraform

```bash
terraform init
```

This will:
- Download required provider plugins (AWS, Azure)
- Initialize the backend
- Set up modules

### Step 3: Review the Plan

```bash
terraform plan
```

Review the output to ensure:
- Correct resources will be created
- No unintended changes
- Proper naming conventions

### Step 4: Apply Configuration

```bash
terraform apply
```

Type `yes` when prompted to confirm deployment.

### Step 5: **CRITICAL** - Configure Azure Connection String

**After Terraform deployment completes, you MUST configure the Azure connection string:**

```bash
# 1. Get the Azure Storage Account connection string
az storage account show-connection-string \
  --name $(terraform output -raw azure_storage_account_name) \
  --resource-group $(terraform output -raw azure_resource_group_name) \
  --output tsv

# 2. Store it in AWS Secrets Manager
SECRET_NAME=$(terraform output -raw aws_secrets_manager_secret_name)

aws secretsmanager put-secret-value \
  --secret-id "$SECRET_NAME" \
  --secret-string '{"connection_string":"PASTE_CONNECTION_STRING_HERE"}' \
  --region $(terraform output -raw aws_region 2>/dev/null || echo "us-east-1")
```

**⚠️ Important:** Replace `PASTE_CONNECTION_STRING_HERE` with the actual connection string from step 1.

### Step 6: Verify Deployment

After successful deployment and secrets configuration:

1. **Check Lambda Function**:
```bash
aws lambda list-functions --query 'Functions[?contains(FunctionName, `s3-azure-sync`)].FunctionName'
```

2. **Check EventBridge Rule**:
```bash
aws events list-rules --name-prefix s3-azure-sync
```

3. **Check Azure Storage Account**:
```bash
az storage account list --query "[?resourceGroup=='$(terraform output -raw azure_resource_group_name)'].name"
```

4. **Verify Secret Configuration**:
```bash
# This should NOT show PLACEHOLDER
aws secretsmanager get-secret-value \
  --secret-id $(terraform output -raw aws_secrets_manager_secret_name) \
  --query 'SecretString' \
  --output text
```

5. **Trigger Manual Test**:
```bash
aws lambda invoke \
  --function-name $(terraform output -raw aws_lambda_function_name) \
  --invocation-type RequestResponse \
  output.json

cat output.json
```

**Expected output:** Should show sync statistics, not errors about missing connection string.

## Monitoring and Operations

### CloudWatch Logs

View Lambda execution logs:
```bash
aws logs tail /aws/lambda/s3-azure-sync-function --follow
```

### Metrics to Monitor

1. **Lambda Metrics**:
   - Invocations
   - Errors
   - Duration
   - Throttles

2. **S3 Metrics**:
   - GetObject requests
   - BytesDownloaded

3. **EventBridge Metrics**:
   - Invocations
   - FailedInvocations

### Alerting (Recommended)

Set up CloudWatch alarms for:
- Lambda function errors > 0
- Lambda function duration > threshold
- EventBridge failed invocations > 0

## Cost Estimation

> **📊 For detailed cost breakdown with formulas, see [COST_ANALYSIS.md](COST_ANALYSIS.md)**
>
> The comprehensive cost analysis includes:
> - Service-by-service pricing breakdown
> - Multiple usage scenarios (10GB to 2TB)
> - Cost optimization strategies
> - Full vs incremental sync comparisons
> - Cost calculator formulas
> - Break-even analysis

### Quick Cost Summary

| Data Volume | Configuration | Monthly Cost | Annual Cost |
|-------------|--------------|--------------|-------------|
| **10 GB** | Incremental, No Versioning | $0.68 | $8.16 |
| **100 GB** | Incremental, No Versioning | $1.47 | $17.64 |
| **500 GB** | Incremental, No Versioning | $8.52 | $102.24 |
| **2 TB** | Incremental, No Versioning | $38.71 | $464.52 |

**Recommended:** Use incremental sync mode to save 70-85% on costs!

### AWS Costs (Monthly, approximate)

- **Lambda**:
  - Executions: 6/day × 30 days = 180 invocations
  - Duration: ~5 minutes per execution (depends on data volume)
  - Cost: ~$0.00 (covered by permanent free tier)

- **EventBridge**:
  - Free tier covers this usage
  - Cost: $0.00

- **Secrets Manager**:
  - 1 secret × $0.40/month = $0.40

- **S3 API Requests**:
  - GET requests: varies by object count
  - Cost: ~$0.00 - $0.50/month

- **Data Transfer** (egress from AWS) - **PRIMARY COST DRIVER**:
  - First 100 GB/month: **FREE** (2024 policy change)
  - Next 9.9 TB/month: $0.09/GB
  - Example: 500 GB/month = (500-100) × $0.09 = $36.00

**Estimated AWS Total**: $0.40 - $45.00/month (varies with data volume)

### Azure Costs (Monthly, approximate)

- **Storage Account**:
  - Standard tier
  - Cost: ~$0.00 (minimal/negligible)

- **Data Ingress**:
  - **FREE** (Azure doesn't charge for incoming data)

- **Blob Storage**:
  - Hot tier (LRS): $0.0184/GB/month
  - Example: 100 GB = $1.84/month

- **Write Operations**:
  - PUT operations: $0.05 per 10,000 transactions
  - Example: ~$0.90/month for 1,000 objects

- **Versioning** (optional):
  - Additional storage for versions
  - Can be disabled to save ~50%

**Estimated Azure Total**: $0.27 - $50.00/month (varies with storage volume)

### Total Monthly Cost Summary

| Scenario | AWS | Azure | **Total** |
|----------|-----|-------|-----------|
| Small (10 GB) | $0.41 | $0.27 | **$0.68** |
| Medium (100 GB) | $0.50 | $0.97 | **$1.47** |
| Large (500 GB) | $3.60 | $4.92 | **$8.52** |
| Enterprise (2 TB) | $19.03 | $19.68 | **$38.71** |

*Costs assume incremental sync mode. See COST_ANALYSIS.md for full sync costs.*

**💡 Cost Optimization Tips:**
1. Use incremental sync mode (70-85% savings)
2. Disable versioning if not needed (~50% Azure savings)
3. First 100 GB data transfer from AWS is FREE
4. Compress data before transfer (60% bandwidth reduction)

## Assumptions

1. **Existing S3 Bucket**:
   - Bucket already exists and contains data
   - Bucket is in the same region as Lambda function
   - No bucket policies blocking the IAM role access

2. **Network**:
   - Lambda has internet access (default VPC or NAT Gateway if in VPC)
   - No restrictive network ACLs

3. **Data Volume**:
   - Moderate data volume (< 10,000 objects)
   - Total data size < 100 GB per sync
   - For larger volumes, consider pagination and Lambda timeout adjustments

4. **File Types**:
   - All file types supported
   - No special processing required
   - Binary-safe transfer

5. **Sync Behavior**:
   - Full sync on each run (compares all objects)
   - Overwrites existing blobs if source is newer
   - Does NOT delete files from Azure if deleted from S3 (one-way backup)

6. **Credentials**:
   - Azure storage account connection string will be provided manually
   - No Azure Managed Identity integration (cross-cloud limitation)

7. **Compliance**:
   - Data can be transferred across cloud providers
   - No data residency restrictions
   - Standard encryption sufficient (no special compliance requirements)

## Maintenance

### Regular Tasks

1. **Monitor CloudWatch Logs** (weekly):
   - Check for errors or warnings
   - Review sync completion messages

2. **Review Costs** (monthly):
   - Check AWS billing dashboard
   - Monitor data transfer costs

3. **Update Lambda Runtime** (quarterly):
   - Update to latest Python runtime version
   - Test thoroughly before production deployment

4. **Rotate Azure Credentials** (every 90 days):
   - Generate new connection string in Azure
   - Update AWS Secrets Manager
   - Lambda will use new credentials on next execution

### Troubleshooting

**Issue**: Lambda timeout
- **Solution**: Increase Lambda timeout in `variables.tf` (default: 300s)

**Issue**: Memory errors in Lambda
- **Solution**: Increase Lambda memory in `variables.tf` (default: 512 MB)

**Issue**: Authentication errors to Azure
- **Solution**: Verify connection string in Secrets Manager

**Issue**: S3 access denied
- **Solution**: Check IAM role permissions and bucket policies

## Future Enhancements

1. **Incremental Sync**:
   - Track last sync timestamp
   - Only sync modified/new files
   - Reduce data transfer costs

2. **Multi-Region**:
   - Support multiple S3 buckets
   - Replicate to multiple Azure regions

3. **Notifications**:
   - SNS notifications on sync completion/failure
   - Email alerts for errors

4. **Customer-Managed Keys**:
   - Use Azure Key Vault for encryption keys
   - Enhanced key management control

5. **Private Endpoints**:
   - Configure Azure Private Link
   - Eliminate public internet exposure

6. **Compression**:
   - Compress data before transfer
   - Reduce bandwidth and storage costs

## Cleanup

To destroy all resources:

```bash
terraform destroy
```

**Warning**: This will delete:
- Lambda function and logs
- EventBridge rule
- IAM roles and policies
- Azure Resource Group, Storage Account, and all blobs
- Secrets in Secrets Manager

The source S3 bucket will **NOT** be deleted (as it's an existing bucket).

## Support and Contact

For issues or questions:
1. Check CloudWatch Logs for Lambda errors
2. Review Terraform plan/apply output
3. Consult AWS and Azure documentation
4. Review this README for troubleshooting steps

## License

This Terraform configuration is provided as-is for the DevOps role assessment.

## References

- [AWS Lambda Documentation](https://docs.aws.amazon.com/lambda/)
- [AWS EventBridge Documentation](https://docs.aws.amazon.com/eventbridge/)
- [Azure Blob Storage Documentation](https://docs.microsoft.com/en-us/azure/storage/blobs/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Terraform Azure Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
