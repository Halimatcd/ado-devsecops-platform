#!/usr/bin/env bash
# Step 2b: create team projects and Entra ID security groups (idempotent)
set -euo pipefail

ORG="https://dev.azure.com/halimat-devsecops-platform"

create_project () {
  local name="$1" desc="$2"
  if az devops project show --org "$ORG" --project "$name" >/dev/null 2>&1; then
    echo "exists: project $name"
  else
    az devops project create --org "$ORG" --name "$name" \
      --visibility private --process Agile --source-control git \
      --description "$desc" --query name -o tsv
  fi
}

create_project team-alpha-payments "Team Alpha: payments API (Python)"
create_project team-bravo-web      "Team Bravo: web frontend (Node)"

# Don't call this GROUPS: that name is reserved by bash
ADO_GROUPS=(
  sg-ado-platform-admins
  sg-ado-appsec
  sg-ado-alpha-leads
  sg-ado-alpha-devs
  sg-ado-bravo-leads
  sg-ado-bravo-devs
  sg-ado-auditors
)

for g in "${ADO_GROUPS[@]}"; do
  existing=$(az ad group list --filter "displayName eq '$g'" --query "[0].id" -o tsv)
  if [ -n "$existing" ]; then
    echo "exists: group $g"
  else
    az ad group create --display-name "$g" --mail-nickname "$g" \
      --description "Azure DevOps lab: $g" --query displayName -o tsv
  fi
done