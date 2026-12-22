#!/bin/bash
# Puts the database settings into a Kubernetes Secret, so the API pods can read them.
# Secrets never go into Git, so this script (not ArgoCD) creates it.
# Usage: ./infra/scripts/k8s-secret.sh <nonprod|prod>
set -euo pipefail

ENV="${1:?Give an environment: nonprod or prod}"
TF="$(dirname "$0")/tf.sh"

RG="$("$TF" "$ENV" output -raw resource_group_name)"
AKS="$("$TF" "$ENV" output -raw aks_name)"
DB_HOST="$("$TF" "$ENV" output -raw db_host)"
DB_NAME="$("$TF" "$ENV" output -raw db_name)"
DB_USER="$("$TF" "$ENV" output -raw db_user)"
DB_PASSWORD="$("$TF" "$ENV" output -raw db_password)"

# Point kubectl at this environment's cluster
az aks get-credentials --resource-group "$RG" --name "$AKS" --overwrite-existing

# Create the namespace and the secret, or update them if they already exist
kubectl create namespace quicknotes --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic quicknotes-db --namespace quicknotes \
  --from-literal=DB_HOST="$DB_HOST" \
  --from-literal=DB_NAME="$DB_NAME" \
  --from-literal=DB_USER="$DB_USER" \
  --from-literal=DB_PASSWORD="$DB_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Secret quicknotes-db is ready in namespace quicknotes on $AKS"
