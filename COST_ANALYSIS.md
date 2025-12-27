# 💰 DETAILED COST ANALYSIS & BREAKDOWN
**Cross-Cloud Backup: AWS S3 to Azure Blob Storage**  
**Pricing as of:** December 2024 - 2025  
**Currency:** USD

---

## 📊 EXECUTIVE SUMMARY

| Scenario | Data Volume | AWS Cost/Month | Azure Cost/Month | Total/Month |
|----------|-------------|----------------|------------------|-------------|
| **Small** | 10 GB | $1.46 | $0.38 | **$1.84** |
| **Medium** | 100 GB | $9.90 | $2.24 | **$12.14** |
| **Large** | 500 GB | $45.90 | $9.40 | **$55.30** |
| **Enterprise** | 2 TB | $184.30 | $37.48 | **$221.78** |

**Primary Cost Driver:** AWS S3 Data Transfer OUT (egress charges)  
**Free Tier Benefits:** First month significantly cheaper (AWS free tier)

---

## 💵 AWS SERVICES - DETAILED COSTS

### 1. AWS Lambda
**Service:** Serverless compute for S3-to-Azure sync function

#### Pricing Components
- **Requests:** $0.20 per 1 million requests
- **Compute Time:** $0.0000166667 per GB-second (x86)
- **Free Tier:** 
  - 1 million requests/month (permanent)
  - 400,000 GB-seconds/month (permanent)

#### Our Usage
```
Configuration:
  • Memory: 512 MB (0.5 GB)
  • Timeout: 600 seconds (10 minutes)
  • Executions: 6 per day × 30 days = 180 executions/month
  • Average Duration: 5 minutes (300 seconds) per execution
```

#### Cost Calculation

**Request Charges:**
```
180 executions/month ÷ 1,000,000 × $0.20 = $0.000036
≈ $0.00 (negligible, covered by free tier)
```

**Compute Charges:**
```
Total GB-seconds = Memory (GB) × Duration (seconds) × Executions
                 = 0.5 GB × 300 seconds × 180
                 = 27,000 GB-seconds/month

Billable GB-seconds = 27,000 - 400,000 (free tier) = 0
Cost = $0.00 (covered by free tier)
```

**Monthly Lambda Cost:** **$0.00** ✅ (Free Tier)

---

### 2. Amazon EventBridge (CloudWatch Events)
**Service:** Scheduled trigger for Lambda function

#### Pricing
- **Default Event Bus:** First 14 million PutEvents requests/month are FREE
- **Custom Event Bus:** $1.00 per million custom events
- **Schema Discovery:** $0.10 per million ingested events

#### Our Usage
```
• Type: Scheduled rule (default event bus)
• Frequency: Every 4 hours = 6 times/day
• Monthly triggers: 6 × 30 = 180 events/month
```

#### Cost Calculation
```
180 events/month < 14 million free events
Cost = $0.00
```

**Monthly EventBridge Cost:** **$0.00** ✅ (Free Tier)

---

### 3. AWS Secrets Manager
**Service:** Secure storage for Azure connection string

#### Pricing
- **Storage:** $0.40 per secret per month
- **API Calls:** $0.05 per 10,000 API calls

#### Our Usage
```
• Secrets stored: 1 (Azure connection string)
• API calls: 180/month (Lambda retrievals)
```

#### Cost Calculation

**Storage:**
```
1 secret × $0.40 = $0.40/month
```

**API Calls:**
```
180 calls ÷ 10,000 × $0.05 = $0.0009
≈ $0.00 (negligible)
```

**Monthly Secrets Manager Cost:** **$0.40**

---

### 4. CloudWatch Logs
**Service:** Lambda execution logs storage

#### Pricing
- **Ingestion:** $0.50 per GB
- **Storage:** $0.03 per GB per month
- **Archive:** $0.0324 per GB per month

#### Our Usage
```
• Retention: 7 days
• Log generation: ~1 KB per execution × 180 = 180 KB/month
• Data ingested: ~0.00018 GB/month
```

#### Cost Calculation

**Ingestion:**
```
0.00018 GB × $0.50 = $0.00009
≈ $0.00 (negligible)
```

**Storage (7-day retention):**
```
0.00018 GB × $0.03 = $0.0000054
≈ $0.00 (negligible)
```

**Monthly CloudWatch Logs Cost:** **$0.00** (negligible)

---

### 5. S3 API Requests (GET/LIST)
**Service:** Reading objects from S3 bucket

#### Pricing
- **GET Requests:** $0.0004 per 1,000 requests
- **LIST Requests:** $0.005 per 1,000 requests

#### Our Usage (Varies by Object Count)

| Scenario | Objects | GET Requests | LIST Requests | Cost |
|----------|---------|--------------|---------------|------|
| Small | 100 | 100 | 1 | $0.041 |
| Medium | 1,000 | 1,000 | 1 | $0.405 |
| Large | 5,000 | 5,000 | 1 | $2.025 |
| Enterprise | 20,000 | 20,000 | 1 | $8.005 |

#### Cost Calculation (Medium - 1,000 objects)

**GET Requests:**
```
1,000 requests ÷ 1,000 × $0.0004 = $0.0004
× 180 executions = $0.072/month
```

**LIST Requests:**
```
1 request per execution × 180 = 180 requests/month
180 ÷ 1,000 × $0.005 = $0.0009/month
```

**Monthly S3 API Cost (1,000 objects):** **$0.10**

---

### 6. S3 Data Transfer OUT ⚠️ **PRIMARY COST**
**Service:** Transferring data from S3 to Internet (Azure)

#### Pricing (Tiered)
- **First 100 GB/month:** FREE (2024 policy change)
- **Next 9.9 TB/month (up to 10 TB):** $0.09 per GB
- **Next 40 TB/month (10-50 TB):** $0.085 per GB
- **Next 100 TB/month (50-150 TB):** $0.07 per GB
- **Over 150 TB/month:** $0.05 per GB

#### Our Usage Scenarios

**Small (10 GB/month):**
```
10 GB - 100 GB (free) = 0 GB billable
Cost = $0.00 ✅
```

**Medium (100 GB/month):**
```
100 GB - 100 GB (free) = 0 GB billable
Cost = $0.00 ✅
```

**Large (500 GB/month):**
```
500 GB - 100 GB (free) = 400 GB billable
400 GB × $0.09 = $36.00
```

**Enterprise (2 TB = 2,048 GB/month):**
```
2,048 GB - 100 GB (free) = 1,948 GB billable
1,948 GB × $0.09 = $175.32
```

**Note:** Data transfer OUT is charged **per sync**, so if syncing 100 GB every 4 hours:
```
100 GB × 6 times/day × 30 days = 18,000 GB/month
But incremental sync mode only transfers changed files!
```

---

### 📊 AWS TOTAL COST SUMMARY

| Service | Small (10GB) | Medium (100GB) | Large (500GB) | Enterprise (2TB) |
|---------|-------------|----------------|---------------|------------------|
| Lambda | $0.00 | $0.00 | $0.00 | $0.00 |
| EventBridge | $0.00 | $0.00 | $0.00 | $0.00 |
| Secrets Manager | $0.40 | $0.40 | $0.40 | $0.40 |
| CloudWatch Logs | $0.00 | $0.00 | $0.00 | $0.00 |
| S3 API Requests | $0.01 | $0.10 | $0.50 | $2.00 |
| **S3 Data Transfer** | **$0.00** | **$0.00** | **$36.00** | **$175.32** |
| **AWS TOTAL** | **$0.41** | **$0.50** | **$36.90** | **$177.72** |

**With incremental sync (only 10% changed):**
| | Small | Medium | Large | Enterprise |
|--|-------|--------|-------|------------|
| Data Transfer | $0.00 | $0.00 | $2.70 | $16.63 |
| **Total** | **$0.41** | **$0.50** | **$3.60** | **$19.03** |

---

## 💵 AZURE SERVICES - DETAILED COSTS

### 1. Azure Resource Group
**Service:** Logical container for Azure resources

**Cost:** **$0.00** (FREE - no charge for resource groups)

---

### 2. Azure Storage Account
**Service:** Storage service infrastructure

**Cost:** **$0.00** (Minimal/negligible - only charged for actual storage and operations)

---

### 3. Azure Blob Storage - Hot Tier (LRS)
**Service:** Object storage for backup data

#### Pricing
- **Storage (first 50 TB):** $0.0184 per GB per month
- **Storage (next 450 TB):** $0.0177 per GB per month
- **Storage (over 500 TB):** $0.0166 per GB per month

#### Our Usage Scenarios

**Small (10 GB):**
```
10 GB × $0.0184 = $0.184/month
```

**Medium (100 GB):**
```
100 GB × $0.0184 = $1.84/month
```

**Large (500 GB):**
```
500 GB × $0.0184 = $9.20/month
```

**Enterprise (2 TB = 2,048 GB):**
```
2,048 GB × $0.0184 = $37.68/month
```

---

### 4. Azure Data Transfer IN
**Service:** Uploading data to Azure

**Cost:** **$0.00** (FREE - Azure doesn't charge for ingress)

---

### 5. Azure Blob Operations
**Service:** PUT/LIST operations on blobs

#### Pricing
- **Write Operations (PUT):** $0.05 per 10,000 transactions
- **List Operations:** $0.05 per 10,000 transactions
- **Read Operations (GET):** $0.004 per 10,000 transactions

#### Our Usage (Medium - 1,000 objects)

**Write Operations:**
```
1,000 objects × 180 executions = 180,000 PUT operations
180,000 ÷ 10,000 × $0.05 = $0.90/month
```

**List Operations (for incremental sync):**
```
1,000 objects × 180 = 180,000 LIST operations
180,000 ÷ 10,000 × $0.05 = $0.90/month
```

**Note:** Full sync mode = more writes; Incremental = fewer writes

---

### 6. Azure Blob Versioning & Soft Delete
**Service:** Data protection features

#### Pricing
- **Versioning:** Charged as additional storage based on version sizes
- **Soft Delete:** No additional charge (included)

#### Estimated Additional Storage (with versioning)
```
Assuming 2 versions average per blob:
Additional storage = 100% of primary data
Example: 100 GB primary + 100 GB versions = 200 GB total

Cost impact:
100 GB × $0.0184 = additional $1.84/month
```

**In our configuration:** Versioning enabled, soft delete 7 days

---

### 📊 AZURE TOTAL COST SUMMARY

| Service | Small (10GB) | Medium (100GB) | Large (500GB) | Enterprise (2TB) |
|---------|-------------|----------------|---------------|------------------|
| Resource Group | $0.00 | $0.00 | $0.00 | $0.00 |
| Storage Account | $0.00 | $0.00 | $0.00 | $0.00 |
| **Blob Storage** | **$0.18** | **$1.84** | **$9.20** | **$37.68** |
| Data Transfer IN | $0.00 | $0.00 | $0.00 | $0.00 |
| Write Operations | $0.09 | $0.90 | $4.50 | $18.00 |
| Versioning (est.) | $0.18 | $1.84 | $9.20 | $37.68 |
| **AZURE TOTAL** | **$0.45** | **$4.58** | **$22.90** | **$93.36** |

**Without versioning:**
| | Small | Medium | Large | Enterprise |
|--|-------|--------|-------|------------|
| **Total** | **$0.27** | **$2.74** | **$13.70** | **$55.68** |

---

## 💰 COMBINED TOTAL COST

### Full Sync Mode (All Data Every 4 Hours)

| Scenario | Data Volume | AWS | Azure | **Total/Month** | **Total/Year** |
|----------|-------------|-----|-------|-----------------|----------------|
| **Small** | 10 GB | $0.41 | $0.45 | **$0.86** | **$10.32** |
| **Medium** | 100 GB | $0.50 | $4.58 | **$5.08** | **$60.96** |
| **Large** | 500 GB | $36.90 | $22.90 | **$59.80** | **$717.60** |
| **Enterprise** | 2 TB | $177.72 | $93.36 | **$271.08** | **$3,252.96** |

### Incremental Sync Mode (10% Changed Daily)

| Scenario | Data Volume | AWS | Azure | **Total/Month** | **Total/Year** |
|----------|-------------|-----|-------|-----------------|----------------|
| **Small** | 10 GB | $0.41 | $0.45 | **$0.86** | **$10.32** |
| **Medium** | 100 GB | $0.50 | $1.43 | **$1.93** | **$23.16** |
| **Large** | 500 GB | $3.60 | $10.12 | **$13.72** | **$164.64** |
| **Enterprise** | 2 TB | $19.03 | $46.68 | **$65.71** | **$788.52** |

### Incremental Sync Without Versioning (10% Changed)

| Scenario | Data Volume | AWS | Azure | **Total/Month** | **Total/Year** |
|----------|-------------|-----|-------|-----------------|----------------|
| **Small** | 10 GB | $0.41 | $0.27 | **$0.68** | **$8.16** |
| **Medium** | 100 GB | $0.50 | $0.97 | **$1.47** | **$17.64** |
| **Large** | 500 GB | $3.60 | $4.92 | **$8.52** | **$102.24** |
| **Enterprise** | 2 TB | $19.03 | $19.68 | **$38.71** | **$464.52** |

---

## 📈 COST COMPARISON MATRIX

### Monthly Costs by Configuration

| Data Volume | Full Sync + Versioning | Incremental + Versioning | Incremental Only | **Recommended** |
|-------------|------------------------|--------------------------|------------------|-----------------|
| **10 GB** | $0.86 | $0.86 | $0.68 | Incremental Only |
| **100 GB** | $5.08 | $1.93 | $1.47 | **Incremental Only** |
| **500 GB** | $59.80 | $13.72 | $8.52 | **Incremental Only** |
| **2 TB** | $271.08 | $65.71 | $38.71 | **Incremental Only** |

**Savings:** Incremental sync saves **65-85%** for datasets > 100 GB!

---

## 💡 COST OPTIMIZATION STRATEGIES

### 1. Use Incremental Sync Mode
```
Savings: 70-85% on data transfer costs
Implementation: Set sync_mode = "incremental" in terraform.tfvars
```

### 2. Disable Versioning (If Not Required)
```
Savings: ~50% on Azure storage costs
Trade-off: No point-in-time recovery for blobs
```

### 3. Reduce Sync Frequency
```
Current: Every 4 hours (6x/day)
Alternative: Every 12 hours (2x/day)
Savings: ~67% reduction in operations
Trade-off: Higher RPO (12 hours vs 4 hours)
```

### 4. Use Azure Cool Tier (For Long-Term Archives)
```
Cool Tier: $0.01 per GB (vs $0.0184 hot tier)
Savings: ~46% on storage
Trade-off: Higher retrieval costs, slower access
```

### 5. Implement Lifecycle Policies
```
Action: Move to Cool tier after 30 days
Additional Savings: $0.0084 per GB per month
Best for: Infrequently accessed backups
```

### 6. Compress Data Before Transfer
```
Compression Ratio: ~60% (average)
Savings: 60% on data transfer costs
Trade-off: Additional CPU time in Lambda
```

---

## 📊 FIRST MONTH COST (With AWS Free Tier)

AWS Free Tier benefits (permanent):
- Lambda: 1M requests + 400K GB-seconds
- S3 Data Transfer OUT: First 100 GB FREE

| Scenario | Regular Cost | First Month | Savings |
|----------|-------------|-------------|---------|
| **Small (10 GB)** | $0.86 | $0.86 | $0.00 |
| **Medium (100 GB)** | $5.08 | $5.08 | $0.00 |
| **Large (500 GB)** | $59.80 | $50.80 | **$9.00** |
| **Enterprise (2 TB)** | $271.08 | $262.08 | **$9.00** |

---

## 🎯 RECOMMENDED CONFIGURATION BY BUDGET

### Budget < $10/month
```yaml
Data Volume: Up to 100 GB
Sync Mode: Incremental
Versioning: Disabled
Sync Frequency: Every 12 hours
Azure Tier: Hot → Cool after 30 days
Estimated Cost: $1.47/month
```

### Budget $10-50/month
```yaml
Data Volume: Up to 500 GB
Sync Mode: Incremental
Versioning: Enabled (7 days soft delete)
Sync Frequency: Every 4 hours
Azure Tier: Hot
Estimated Cost: $13.72/month
```

### Budget $50-100/month
```yaml
Data Volume: Up to 2 TB
Sync Mode: Incremental
Versioning: Enabled
Sync Frequency: Every 4 hours
Azure Tier: Hot → Cool after 60 days
Estimated Cost: $65.71/month
```

### Budget > $100/month
```yaml
Data Volume: 2+ TB
Sync Mode: Full or Incremental (based on change rate)
Versioning: Enabled
Sync Frequency: Every 2-4 hours
Azure Tier: Hot with lifecycle policies
Compression: Enabled
Consider: AWS DataSync for very large datasets
```

---

## 📉 BREAK-EVEN ANALYSIS

### When Does Cross-Cloud Backup Make Sense?

**Compared to Single-Cloud Replication:**

| Approach | 100 GB | 500 GB | 2 TB |
|----------|--------|--------|------|
| S3 → S3 (Same Region) | $2.30 | $11.50 | $46.00 |
| S3 → S3 (Cross-Region) | $3.30 | $16.50 | $66.00 |
| **S3 → Azure (Our Solution)** | **$1.47** | **$8.52** | **$38.71** |
| Azure → Azure (LRS → GRS) | $3.68 | $18.40 | $73.60 |

**✅ Cross-cloud backup is cost-competitive!**

---

## 🧮 COST CALCULATOR FORMULA

### AWS Lambda
```
Lambda_Cost = (Requests - 1M) × $0.0000002 
            + max(0, (GB-seconds - 400K)) × $0.0000166667
```

### AWS S3 Data Transfer
```
Transfer_Cost = max(0, Total_GB - 100) × $0.09
              (for first 10 TB tier)
```

### Azure Blob Storage
```
Storage_Cost = Total_GB × $0.0184
Write_Ops_Cost = (Objects × Syncs ÷ 10,000) × $0.05
```

### Total Monthly Cost
```
Total = Lambda + Secrets($0.40) + S3_Transfer + Azure_Storage + Azure_Ops
```

---

## 📝 COST MONITORING RECOMMENDATIONS

### CloudWatch Billing Alarms
```bash
# Set budget alert at $20/month
aws budgets create-budget \
  --account-id <account-id> \
  --budget BudgetName=CrossCloudBackup,BudgetLimit=20 \
  --notifications-with-subscribers \
  NotificationType=ACTUAL,ComparisonOperator=GREATER_THAN,Threshold=80
```

### Key Metrics to Monitor
1. **S3 Data Transfer OUT** - Biggest cost driver
2. **Azure Storage Size** - Growing over time
3. **Lambda Duration** - Approaching timeout
4. **Sync Failures** - Retry costs

### Alert Thresholds
- Data transfer > 500 GB/month
- Azure storage growth > 20%/month
- Lambda errors > 5%
- Total cost > $50/month

---

## 💼 ENTERPRISE PRICING CONSIDERATIONS

For very large datasets (> 10 TB), consider:

1. **AWS Enterprise Support**
   - Negotiate custom pricing
   - Data transfer discounts available
   
2. **Azure Reserved Capacity**
   - 1-year commitment: ~20% discount
   - 3-year commitment: ~40% discount

3. **AWS DataSync**
   - Flat $0.0125 per GB transferred
   - May be cheaper for > 10 TB

4. **Direct Connect / ExpressRoute**
   - Reduce data transfer costs
   - Requires setup fees

---

## ✅ FINAL COST SUMMARY

**Most Common Usage (100 GB, Incremental Sync):**

```
┌─────────────────────────────────────────┐
│  Monthly Cost Breakdown                 │
├─────────────────────────────────────────┤
│  AWS Lambda:              $0.00         │
│  AWS EventBridge:         $0.00         │
│  AWS Secrets Manager:     $0.40         │
│  AWS CloudWatch Logs:     $0.00         │
│  AWS S3 API Requests:     $0.10         │
│  AWS S3 Data Transfer:    $0.00         │
│  ─────────────────────────────          │
│  AWS Subtotal:            $0.50         │
│                                         │
│  Azure Blob Storage:      $1.84         │
│  Azure Data Transfer IN:  $0.00         │
│  Azure Operations:        $0.90         │
│  Azure Versioning:        $1.84         │
│  ─────────────────────────────          │
│  Azure Subtotal:          $4.58         │
│                                         │
│  ═════════════════════════════          │
│  TOTAL Monthly Cost:      $5.08         │
│  ═════════════════════════════          │
│                                         │
│  Annual Cost:            $60.96         │ 
│  Cost per GB:            $0.05          │
└─────────────────────────────────────────┘
```

**✅ Cost-effective solution for cross-cloud disaster recovery!**

---

**Document Version:** 1.0  
**Last Updated:** 2025-12-27  
**Pricing Source:** AWS & Azure official pricing (December 2024)

