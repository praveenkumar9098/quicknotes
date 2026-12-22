#!/bin/bash
# Run ONCE, before any Terraform. Creates the Storage Account that holds Terraform's state.
# Terraform can't create the place where it stores its own state, so a script does it.
set -euo pipefail

RG=rg-tfstate
LOCATION=canadacentral
SA=tfstateqn$RANDOM   # must be unique in Azure: 3-24 lowercase letters and numbers

az group create --name "$RG" --location "$LOCATION" --output none
az storage account create --resource-group "$RG" --name "$SA" \
  --sku Standard_LRS --min-tls-version TLS1_2 --allow-blob-public-access false --output none
az storage container create --name tfstate --account-name "$SA" --auth-mode key --output none

echo ""
echo "Done. Your state storage account is: $SA"
echo "Run this in every new terminal before using Terraform:"
echo "  export TFSTATE_SA=$SA"
