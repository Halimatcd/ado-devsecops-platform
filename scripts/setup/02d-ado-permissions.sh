#!/usr/bin/env bash
# Step 2d: map Entra ID groups to Azure DevOps roles (idempotent)
set -euo pipefail

ORG="https://dev.azure.com/halimat-devsecops-platform"

# Find a built-in Azure DevOps group. Empty project = organization level.
ado_group () {
  local project="$1" name="$2"
  if [ -z "$project" ]; then
    az devops security group list --org "$ORG" --scope organization \
      --query "graphGroups[?displayName=='$name'].descriptor | [0]" -o tsv
  else
    az devops security group list --org "$ORG" --project "$project" \
      --query "graphGroups[?displayName=='$name'].descriptor | [0]" -o tsv
  fi
}

# Put an Entra group inside an Azure DevOps group
grant () {
  local entra="$1" project="$2" role="$3"
  local where="${project:-organization}/$role"
  local target; target=$(ado_group "$project" "$role")
  if [ -z "$target" ]; then echo "ERROR: $where not found"; exit 1; fi

  if az devops security group membership list --org "$ORG" --id "$target" \
       --relationship members --query "*.displayName" -o tsv | grep -qx "$entra"; then
    echo "exists:  $entra -> $where"; return
  fi

  local oid; oid=$(az ad group list --filter "displayName eq '$entra'" --query "[0].id" -o tsv)
  local member; member=$(az devops security group create --org "$ORG" --scope organization \
       --origin-id "$oid" --query descriptor -o tsv)
  az devops security group membership add --org "$ORG" --group-id "$target" --member-id "$member" -o none
  echo "granted: $entra -> $where"
}

# Organization
grant sg-ado-platform-admins ""                   "Project Collection Administrators"

# Platform project: platform team owns it, AppSec co-edits policy, everyone else reads
grant sg-ado-platform-admins platform-engineering "Project Administrators"
grant sg-ado-appsec          platform-engineering "Contributors"
for g in sg-ado-alpha-leads sg-ado-alpha-devs sg-ado-bravo-leads sg-ado-bravo-devs sg-ado-auditors; do
  grant "$g" platform-engineering "Readers"
done

# Team Alpha: only Alpha writes; AppSec and auditors read
grant sg-ado-alpha-leads team-alpha-payments "Contributors"
grant sg-ado-alpha-devs  team-alpha-payments "Contributors"
grant sg-ado-appsec      team-alpha-payments "Readers"
grant sg-ado-auditors    team-alpha-payments "Readers"

# Team Bravo: only Bravo writes; AppSec and auditors read
grant sg-ado-bravo-leads team-bravo-web "Contributors"
grant sg-ado-bravo-devs  team-bravo-web "Contributors"
grant sg-ado-appsec      team-bravo-web "Readers"
grant sg-ado-auditors    team-bravo-web "Readers"