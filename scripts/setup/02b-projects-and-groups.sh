#!/usr/bin/env bash
# Step 2b: create team projects and Entra ID security groups
set -euo pipefail

ORG="https://dev.azure.com/halimat-devsecops-platform"

# --- Azure DevOps projects ---
az devops project create --org "$ORG" --name team-alpha-payments \
  --visibility private --process Agile --source-control git \
  --description "Team Alpha: payments API (Python)" --query name -o tsv

az devops project create --org "$ORG" --name team-bravo-web \
  --visibility private --process Agile --source-control git \
  --description "Team Bravo: web frontend (Node)" --query name -o tsv

# --- Entra ID security groups ---
GROUPS=(
  sg-ado-platform-admins   # platform team: templates, agent pools, org settings
  sg-ado-appsec            # security champions: waivers, required reviewers
  sg-ado-alpha-leads       # Team Alpha leads: approve prod deploys
  sg-ado-alpha-devs        # Team Alpha developers
  sg-ado-bravo-leads       # Team Bravo leads
  sg-ado-bravo-devs        # Team Bravo developers
  sg-ado-auditors          # read-only audit access
)

for g in "${GROUPS[@]}"; do
  if az ad group show --group "$g" >/dev/null 2>&1; then
    echo "exists: $g"
  else
    az ad group create --display-name "$g" --mail-nickname "$g" \
      --description "Azure DevOps lab: $g" --query displayName -o tsv
  fi
done