#!/bin/bash
# ==============================================================================
# Terraform Deployment Script
# ==============================================================================
# This script automates the deployment of cross-cloud backup infrastructure
# ==============================================================================

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# ==============================================================================
# Pre-flight Checks
# ==============================================================================

print_info "Running pre-flight checks..."

# Check Terraform installation
if ! command -v terraform &> /dev/null; then
    print_error "Terraform is not installed. Please install Terraform >= 1.5.0"
    exit 1
fi

TERRAFORM_VERSION=$(terraform version -json | jq -r '.terraform_version')
print_success "Terraform version: $TERRAFORM_VERSION"

# Check AWS CLI
if ! command -v aws &> /dev/null; then
    print_warning "AWS CLI is not installed. It's recommended for testing."
else
    print_success "AWS CLI is installed"
fi

# Check Azure CLI
if ! command -v az &> /dev/null; then
    print_warning "Azure CLI is not installed. It's recommended for getting connection strings."
else
    print_success "Azure CLI is installed"
fi

# Check if terraform.tfvars exists
if [ ! -f "terraform.tfvars" ]; then
    print_error "terraform.tfvars not found!"
    print_info "Please copy terraform.tfvars.example to terraform.tfvars and update with your values:"
    print_info "  cp terraform.tfvars.example terraform.tfvars"
    exit 1
fi

print_success "terraform.tfvars found"

# ==============================================================================
# Install Lambda Dependencies
# ==============================================================================

print_info "Installing Lambda dependencies..."

if [ ! -d "lambda/package" ]; then
    mkdir -p lambda/package
fi

# Install Python dependencies to package directory
pip install -r lambda/requirements.txt -t lambda/package/ --quiet

print_success "Lambda dependencies installed"

# ==============================================================================
# Terraform Init
# ==============================================================================

print_info "Initializing Terraform..."
terraform init -upgrade

print_success "Terraform initialized"

# ==============================================================================
# Terraform Format
# ==============================================================================

print_info "Formatting Terraform files..."
terraform fmt -recursive

print_success "Terraform files formatted"

# ==============================================================================
# Terraform Validate
# ==============================================================================

print_info "Validating Terraform configuration..."
terraform validate

print_success "Terraform configuration is valid"

# ==============================================================================
# Terraform Plan
# ==============================================================================

print_info "Creating Terraform plan..."
terraform plan -out=plan.out

print_success "Terraform plan created"

# ==============================================================================
# Confirm Deployment
# ==============================================================================

echo ""
print_warning "========================================"
print_warning "  REVIEW THE PLAN ABOVE CAREFULLY"
print_warning "========================================"
echo ""

read -p "Do you want to proceed with deployment? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    print_info "Deployment cancelled"
    exit 0
fi

# ==============================================================================
# Terraform Apply
# ==============================================================================

print_info "Applying Terraform configuration..."
terraform apply plan.out

print_success "Terraform deployment completed!"

# ==============================================================================
# Post-Deployment Instructions
# ==============================================================================

echo ""
print_success "========================================"
print_success "  DEPLOYMENT SUCCESSFUL!"
print_success "========================================"
echo ""

print_info "Next steps:"
echo ""
echo "1. Get Azure Storage Account connection string:"
echo "   Run the commands shown in the Terraform output above"
echo ""
echo "2. Store the connection string in AWS Secrets Manager:"
echo "   The command is provided in the Terraform output"
echo ""
echo "3. Test the Lambda function:"
echo "   aws lambda invoke --function-name <function-name> output.json"
echo ""
echo "4. Monitor CloudWatch Logs:"
echo "   aws logs tail /aws/lambda/<function-name> --follow"
echo ""

print_success "Deployment script completed!"
