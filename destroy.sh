#!/bin/bash
# ==============================================================================
# Terraform Destroy Script
# ==============================================================================
# This script safely destroys all infrastructure created by Terraform
# ==============================================================================

set -e

# Colors
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${RED}========================================"
echo -e "  WARNING: INFRASTRUCTURE DESTRUCTION"
echo -e "========================================${NC}"
echo ""
echo "This will destroy ALL resources created by Terraform, including:"
echo "  - Lambda function and CloudWatch logs"
echo "  - EventBridge rule"
echo "  - IAM roles and policies"
echo "  - Azure Resource Group and Storage Account (including all blobs)"
echo "  - Secrets Manager secret"
echo ""
echo -e "${YELLOW}The source S3 bucket will NOT be deleted.${NC}"
echo ""

read -p "Are you absolutely sure you want to destroy all resources? (type 'destroy' to confirm): " CONFIRM

if [ "$CONFIRM" != "destroy" ]; then
    echo "Destruction cancelled"
    exit 0
fi

echo ""
echo "Destroying infrastructure..."
terraform destroy

echo ""
echo -e "${YELLOW}All resources have been destroyed.${NC}"
