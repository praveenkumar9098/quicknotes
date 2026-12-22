#!/bin/bash
# Runs Terraform for one environment, with the right state file.
# Usage:    ./infra/scripts/tf.sh <shared|nonprod|prod> <terraform command>
# Examples: ./infra/scripts/tf.sh shared plan
#           ./infra/scripts/tf.sh nonprod apply
#           ./infra/scripts/tf.sh nonprod output db_host
set -euo pipefail

ENV="${1:?Give an environment: shared, nonprod or prod}"
shift

: "${TFSTATE_SA:?Set TFSTATE_SA first, e.g. export TFSTATE_SA=tfstateqn12345}"
export TF_VAR_state_storage_account="$TFSTATE_SA"

cd "$(dirname "$0")/../terraform/envs/$ENV"

# Connect to this environment's state file: quicknotes-<env>.tfstate
terraform init -input=false -reconfigure \
  -backend-config="resource_group_name=rg-tfstate" \
  -backend-config="storage_account_name=$TFSTATE_SA" \
  -backend-config="container_name=tfstate" \
  -backend-config="key=quicknotes-$ENV.tfstate" > /dev/null

terraform "$@"
