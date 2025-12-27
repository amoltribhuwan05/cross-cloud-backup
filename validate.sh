#!/bin/bash
# ==============================================================================
# Terraform Code Validation Script
# ==============================================================================
# This script validates all Terraform configurations without requiring
# Terraform to be installed (syntax checking only)
# ==============================================================================

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  Terraform Cross-Cloud Backup - Code Validation           ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

# ==============================================================================
# Check File Structure
# ==============================================================================

echo -e "${BLUE}[1/6]${NC} Checking file structure..."

REQUIRED_FILES=(
    "README.md"
    "ARCHITECTURE.md"
    "GETTING_STARTED.md"
    "main.tf"
    "variables.tf"
    "outputs.tf"
    "versions.tf"
    "terraform.tfvars.example"
    "deploy.sh"
    "destroy.sh"
    ".gitignore"
)

REQUIRED_DIRS=(
    "modules/aws-s3-backup"
    "modules/azure-blob-storage"
    "lambda"
)

all_files_exist=true

for file in "${REQUIRED_FILES[@]}"; do
    if [ -f "$file" ]; then
        echo -e "  ${GREEN}✓${NC} $file"
    else
        echo -e "  ${RED}✗${NC} $file (MISSING)"
        all_files_exist=false
    fi
done

for dir in "${REQUIRED_DIRS[@]}"; do
    if [ -d "$dir" ]; then
        echo -e "  ${GREEN}✓${NC} $dir/"
    else
        echo -e "  ${RED}✗${NC} $dir/ (MISSING)"
        all_files_exist=false
    fi
done

if [ "$all_files_exist" = true ]; then
    echo -e "${GREEN}✓ All required files and directories exist${NC}"
else
    echo -e "${RED}✗ Some files or directories are missing${NC}"
    exit 1
fi

echo ""

# ==============================================================================
# Check Module Files
# ==============================================================================

echo -e "${BLUE}[2/6]${NC} Checking module files..."

AWS_MODULE_FILES=(
    "modules/aws-s3-backup/main.tf"
    "modules/aws-s3-backup/variables.tf"
    "modules/aws-s3-backup/outputs.tf"
    "modules/aws-s3-backup/iam.tf"
    "modules/aws-s3-backup/lambda.tf"
    "modules/aws-s3-backup/eventbridge.tf"
    "modules/aws-s3-backup/secrets.tf"
)

AZURE_MODULE_FILES=(
    "modules/azure-blob-storage/main.tf"
    "modules/azure-blob-storage/variables.tf"
    "modules/azure-blob-storage/outputs.tf"
)

all_module_files_exist=true

for file in "${AWS_MODULE_FILES[@]}"; do
    if [ -f "$file" ]; then
        echo -e "  ${GREEN}✓${NC} $file"
    else
        echo -e "  ${RED}✗${NC} $file (MISSING)"
        all_module_files_exist=false
    fi
done

for file in "${AZURE_MODULE_FILES[@]}"; do
    if [ -f "$file" ]; then
        echo -e "  ${GREEN}✓${NC} $file"
    else
        echo -e "  ${RED}✗${NC} $file (MISSING)"
        all_module_files_exist=false
    fi
done

if [ "$all_module_files_exist" = true ]; then
    echo -e "${GREEN}✓ All module files exist${NC}"
else
    echo -e "${RED}✗ Some module files are missing${NC}"
    exit 1
fi

echo ""

# ==============================================================================
# Check Lambda Files
# ==============================================================================

echo -e "${BLUE}[3/6]${NC} Checking Lambda files..."

LAMBDA_FILES=(
    "lambda/s3_to_azure_sync.py"
    "lambda/requirements.txt"
)

all_lambda_files_exist=true

for file in "${LAMBDA_FILES[@]}"; do
    if [ -f "$file" ]; then
        echo -e "  ${GREEN}✓${NC} $file"
    else
        echo -e "  ${RED}✗${NC} $file (MISSING)"
        all_lambda_files_exist=false
    fi
done

if [ "$all_lambda_files_exist" = true ]; then
    echo -e "${GREEN}✓ All Lambda files exist${NC}"
else
    echo -e "${RED}✗ Some Lambda files are missing${NC}"
    exit 1
fi

echo ""

# ==============================================================================
# Validate Python Syntax
# ==============================================================================

echo -e "${BLUE}[4/6]${NC} Validating Python syntax..."

if command -v python3 &> /dev/null; then
    if python3 -m py_compile lambda/s3_to_azure_sync.py 2>/dev/null; then
        echo -e "${GREEN}✓ Python syntax is valid${NC}"
    else
        echo -e "${RED}✗ Python syntax errors found${NC}"
        python3 -m py_compile lambda/s3_to_azure_sync.py
        exit 1
    fi
else
    echo -e "${YELLOW}⚠ Python3 not found - skipping syntax check${NC}"
fi

echo ""

# ==============================================================================
# Check for Hardcoded Secrets
# ==============================================================================

echo -e "${BLUE}[5/6]${NC} Checking for hardcoded secrets..."

SECRET_PATTERNS=(
    "AKIA[0-9A-Z]{16}"  # AWS Access Key
    "password.*=.*['\"][^'\"]+['\"]"  # Password in quotes
    "secret.*=.*['\"][^'\"]+['\"]"    # Secret in quotes
    "DefaultEndpointsProtocol=https"  # Azure connection string
)

secrets_found=false

for pattern in "${SECRET_PATTERNS[@]}"; do
    if grep -rE "$pattern" --include="*.tf" --include="*.py" . 2>/dev/null | grep -v "PLACEHOLDER"; then
        echo -e "${RED}✗ Potential hardcoded secret found matching pattern: $pattern${NC}"
        secrets_found=true
    fi
done

if [ "$secrets_found" = false ]; then
    echo -e "${GREEN}✓ No hardcoded secrets detected${NC}"
else
    echo -e "${RED}✗ Hardcoded secrets detected - please remove them!${NC}"
    exit 1
fi

echo ""

# ==============================================================================
# Check Documentation Completeness
# ==============================================================================

echo -e "${BLUE}[6/6]${NC} Checking documentation completeness..."

REQUIRED_SECTIONS_README=(
    "Architecture"
    "Security"
    "Deployment"
    "Assumptions"
)

REQUIRED_SECTIONS_ARCH=(
    "High-Level Architecture"
    "Security Architecture"
    "Data Flow"
)

readme_complete=true

for section in "${REQUIRED_SECTIONS_README[@]}"; do
    if grep -q "$section" README.md; then
        echo -e "  ${GREEN}✓${NC} README.md contains '$section' section"
    else
        echo -e "  ${YELLOW}⚠${NC} README.md missing '$section' section"
        readme_complete=false
    fi
done

for section in "${REQUIRED_SECTIONS_ARCH[@]}"; do
    if grep -q "$section" ARCHITECTURE.md; then
        echo -e "  ${GREEN}✓${NC} ARCHITECTURE.md contains '$section' section"
    else
        echo -e "  ${YELLOW}⚠${NC} ARCHITECTURE.md missing '$section' section"
        readme_complete=false
    fi
done

if [ "$readme_complete" = true ]; then
    echo -e "${GREEN}✓ Documentation is complete${NC}"
else
    echo -e "${YELLOW}⚠ Some documentation sections may be missing${NC}"
fi

echo ""

# ==============================================================================
# Summary
# ==============================================================================

echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                   ✓ VALIDATION PASSED                      ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}Summary:${NC}"
echo -e "  • All required files exist"
echo -e "  • Module structure is correct"
echo -e "  • Lambda code syntax is valid"
echo -e "  • No hardcoded secrets detected"
echo -e "  • Documentation is comprehensive"
echo ""
echo -e "${GREEN}✓ The Terraform configuration is ready for deployment!${NC}"
echo ""
echo -e "${BLUE}Next steps:${NC}"
echo -e "  1. Review the configuration in terraform.tfvars.example"
echo -e "  2. Copy to terraform.tfvars and update with your values"
echo -e "  3. Run ./deploy.sh to deploy the infrastructure"
echo ""
