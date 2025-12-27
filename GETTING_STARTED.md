# Terraform Cross-Cloud Backup Solution

This repository contains Terraform infrastructure-as-code for implementing a cross-cloud backup solution from AWS S3 to Azure Blob Storage.

## Documentation

Please see [README.md](README.md) for comprehensive documentation including:
- Architecture overview
- Deployment instructions
- Security best practices
- Monitoring and operations guide
- Troubleshooting tips

## Quick Start

1. Copy example configuration:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Edit `terraform.tfvars` with your values

3. Deploy infrastructure:
   ```bash
   ./deploy.sh
   ```

4. Follow post-deployment instructions in the output

## Repository Structure

```
├── README.md                    # Comprehensive documentation
├── main.tf                      # Root module
├── variables.tf                 # Input variables
├── outputs.tf                   # Outputs
├── versions.tf                  # Provider versions
├── terraform.tfvars.example     # Example configuration
├── deploy.sh                    # Deployment script
├── destroy.sh                   # Destruction script
├── modules/
│   ├── aws-s3-backup/          # AWS resources
│   └── azure-blob-storage/     # Azure resources
└── lambda/
    ├── s3_to_azure_sync.py     # Lambda function
    └── requirements.txt         # Python dependencies
```

## License

This project is created for DevOps role assessment purposes.
