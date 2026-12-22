#!/bin/bash
# Used only in the pipeline. Turns the pipeline's Azure sign-in into
# ARM_* variables, which Terraform reads to sign in to Azure.
# The AzureCLI@2 task (with addSpnToEnvironment: true) provides
# servicePrincipalId, tenantId and idToken.
export ARM_CLIENT_ID="$servicePrincipalId"
export ARM_TENANT_ID="$tenantId"
export ARM_OIDC_TOKEN="$idToken"
export ARM_USE_OIDC=true
ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_SUBSCRIPTION_ID
