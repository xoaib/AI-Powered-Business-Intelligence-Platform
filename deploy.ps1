<#
.SYNOPSIS
    Comprehensive deployment script for Data Analyst platform (Windows)
.DESCRIPTION
    Handles deployment, destruction, status checking, and validation for the AI-Powered Business Intelligence Platform.
.EXAMPLE
    .\deploy.ps1 deploy
    .\deploy.ps1 destroy
    .\deploy.ps1 validate
#>

param (
    [Parameter(Mandatory=$false)]
    [string]$Command = "help",

    [Parameter(Mandatory=$false)]
    [string]$Profile,

    [Parameter(Mandatory=$false)]
    [string]$Region,

    [Parameter(Mandatory=$false)]
    [string]$ProjectName = "data-analyst"
)

$ErrorActionPreference = "Stop"

# --- Helper Functions ---

function Write-Status {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "[SUCCESS] $Message" -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host "[WARNING] $Message" -ForegroundColor Yellow
}

function Write-ErrorMsg {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Show-Usage {
    Write-Host "Usage: .\deploy.ps1 [Command] [-Profile <AWS_PROFILE>] [-Region <AWS_REGION>]"
    Write-Host ""
    Write-Host "Commands:"
    Write-Host "  deploy           Deploy the complete infrastructure"
    Write-Host "  destroy          Destroy all infrastructure"
    Write-Host "  validate         Validate configuration"
    Write-Host "  bootstrap        Bootstrap CDK (one-time setup)"
    Write-Host "  status           Check deployment status"
    Write-Host ""
    Write-Host "Options:"
    Write-Host "  -Profile         AWS profile to use"
    Write-Host "  -Region          AWS region to use"
}

function Check-Prerequisites {
    if (-not (Get-Command "aws" -ErrorAction SilentlyContinue)) {
        Write-ErrorMsg "AWS CLI is not installed. Please install it and run 'aws configure'."
        exit 1
    }
    if (-not (Get-Command "cdk" -ErrorAction SilentlyContinue)) {
        Write-ErrorMsg "AWS CDK is not installed. Run 'npm install -g aws-cdk'."
        exit 1
    }
    if (-not (Get-Command "python" -ErrorAction SilentlyContinue)) {
        Write-ErrorMsg "Python is not installed."
        exit 1
    }
}

function Validate-Configuration {
    Write-Status "Validating configuration..."
    if (-not (Test-Path "cdk\cdk.json")) {
        Write-ErrorMsg "cdk.json not found. Please run from the project root."
        exit 1
    }
    
    # Simple JSON validation (PowerShell 5.1+)
    try {
        $json = Get-Content "cdk\cdk.json" -Raw | ConvertFrom-Json
        if (-not $json.context.project_name) {
            Write-Warning "project_name not found in cdk.json"
        }
    } catch {
        Write-ErrorMsg "Failed to parse cdk.json"
        exit 1
    }
    Write-Success "Configuration valid."
}

function Set-AwsEnv {
    if ($Profile) {
        $env:AWS_PROFILE = $Profile
        Write-Status "Using AWS Profile: $Profile"
    }
    if ($Region) {
        $env:AWS_DEFAULT_REGION = $Region
        Write-Status "Using AWS Region: $Region"
    }
}

# --- Command Handlers ---

function Invoke-Bootstrap {
    Write-Status "Bootstrapping CDK..."
    cd cdk
    cdk bootstrap
    cd ..
    Write-Success "Bootstrap complete."
}

function Invoke-Deploy {
    Write-Status "Deploying Infrastructure..."
    Validate-Configuration
    
    cd cdk
    # Deploy stacks in order
    Write-Status "Deploying VPC Endpoints..."
    cdk deploy "$ProjectName-vpc-endpoints" --require-approval never
    
    Write-Status "Deploying Backend..."
    cdk deploy "$ProjectName-backend" --require-approval never
    
    Write-Status "Deploying Frontend..."
    cdk deploy "$ProjectName-frontend" --require-approval never
    
    cd ..
    Write-Success "Deployment complete!"
}

function Invoke-Destroy {
    Write-Warning "This will DESTROY all resources. Are you sure?"
    $confirmation = Read-Host "Type 'yes' to confirm"
    if ($confirmation -ne 'yes') {
        Write-Status "Cancelled."
        return
    }

    cd cdk
    Write-Status "Destroying Frontend..."
    cdk destroy "$ProjectName-frontend" --force

    Write-Status "Destroying Backend..."
    cdk destroy "$ProjectName-backend" --force

    Write-Status "Destroying VPC Endpoints..."
    cdk destroy "$ProjectName-vpc-endpoints" --force
    
    cd ..
    Write-Success "Destruction complete."
}

function Invoke-Status {
    Write-Status "Checking stack status..."
    aws cloudformation describe-stacks --stack-name "$ProjectName-frontend" --query "Stacks[0].StackStatus"
    aws cloudformation describe-stacks --stack-name "$ProjectName-backend" --query "Stacks[0].StackStatus"
}

# --- Main Execution ---

Check-Prerequisites
Set-AwsEnv

switch ($Command) {
    "deploy"    { Invoke-Deploy }
    "destroy"   { Invoke-Destroy }
    "validate"  { Validate-Configuration }
    "bootstrap" { Invoke-Bootstrap }
    "status"    { Invoke-Status }
    "help"      { Show-Usage }
    Default     { Show-Usage }
}
