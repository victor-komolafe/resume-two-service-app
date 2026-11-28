#!/usr/bin/env bash
# One-time setup, run by a person (not the pipeline). It creates only what the
# pipeline needs before it can run Terraform itself:
#   - resource providers registered on the subscription
#   - a storage account for Terraform state
#   - an EMPTY resource group that Terraform fills
#   - an identity GitHub Actions signs in as, via OIDC (no password or secret)
# No secret is created or printed. The IDs printed at the end are not credentials.
set -euo pipefail

REPO="victor-komolafe/resume-two-service-app"   # GitHub owner/repo
LOCATION="southafricanorth"
STATE_RG="rg-resume-tfstate"
STATE_SA="sttfresumevk2026"
APP_RG="rg-resume-app"
DEPLOYER="id-github-deployer"

for p in Microsoft.App Microsoft.OperationalInsights Microsoft.ContainerRegistry Microsoft.KeyVault \
         Microsoft.Insights Microsoft.AlertsManagement Microsoft.ManagedIdentity Microsoft.Storage; do
  az provider register --namespace "$p" --output none
done

az group create -n "$STATE_RG" -l "$LOCATION" --output none
az storage account create -n "$STATE_SA" -g "$STATE_RG" -l "$LOCATION" --sku Standard_LRS \
  --allow-blob-public-access false --min-tls-version TLS1_2 --output none
az storage container-rm create --storage-account "$STATE_SA" -n tfstate --output none

az group create -n "$APP_RG" -l "$LOCATION" --output none

az identity create -n "$DEPLOYER" -g "$STATE_RG" -l "$LOCATION" --output none
CLIENT_ID=$(az identity show -n "$DEPLOYER" -g "$STATE_RG" --query clientId -o tsv)
PRINCIPAL_ID=$(az identity show -n "$DEPLOYER" -g "$STATE_RG" --query principalId -o tsv)

# Trust GitHub Actions runs on this repo's main branch only.
az identity federated-credential create --name github-main --identity-name "$DEPLOYER" -g "$STATE_RG" \
  --issuer "https://token.actions.githubusercontent.com" \
  --subject "repo:${REPO}:ref:refs/heads/main" \
  --audiences "api://AzureADTokenExchange" --output none

SUB_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)

# Owner on the app resource group only (it must create role assignments inside it).
az role assignment create --assignee-object-id "$PRINCIPAL_ID" --assignee-principal-type ServicePrincipal \
  --role Owner --scope "/subscriptions/$SUB_ID/resourceGroups/$APP_RG" --output none
# Read/write the Terraform state blob.
az role assignment create --assignee-object-id "$PRINCIPAL_ID" --assignee-principal-type ServicePrincipal \
  --role "Storage Blob Data Contributor" \
  --scope "$(az storage account show -n "$STATE_SA" -g "$STATE_RG" --query id -o tsv)" --output none
# Recover a soft-deleted Key Vault when the environment is rebuilt from scratch.
az role assignment create --assignee-object-id "$PRINCIPAL_ID" --assignee-principal-type ServicePrincipal \
  --role "Key Vault Contributor" --scope "/subscriptions/$SUB_ID" --output none

echo
echo "Add these as GitHub repository VARIABLES (Settings > Secrets and variables > Actions > Variables):"
echo "  AZURE_CLIENT_ID       = $CLIENT_ID"
echo "  AZURE_TENANT_ID       = $TENANT_ID"
echo "  AZURE_SUBSCRIPTION_ID = $SUB_ID"
echo "  TFSTATE_RG            = $STATE_RG"
echo "  TFSTATE_ACCOUNT       = $STATE_SA"
