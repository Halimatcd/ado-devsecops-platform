#!/usr/bin/env bash
# Step 2c: create test personas and add them to Entra groups (idempotent)
set -euo pipefail

DOMAIN="onyekaemesgmail.onmicrosoft.com"
ME="halimat.o@${DOMAIN}"

# alias | display name | group
PERSONAS=(
  "lead.alpha|Alpha Lead (Test)|sg-ado-alpha-leads"
  "dev.alpha|Alpha Developer (Test)|sg-ado-alpha-devs"
  "dev.bravo|Bravo Developer (Test)|sg-ado-bravo-devs"
  "sam.appsec|AppSec Champion (Test)|sg-ado-appsec"
  "audit.reader|Auditor (Test)|sg-ado-auditors"
)

add_member () {
  local group="$1" user_id="$2"
  if [ "$(az ad group member check --group "$group" --member-id "$user_id" --query value -o tsv)" = "true" ]; then
    echo "  already in $group"
  else
    az ad group member add --group "$group" --member-id "$user_id"
    echo "  added to $group"
  fi
}

for p in "${PERSONAS[@]}"; do
  IFS='|' read -r alias display group <<< "$p"
  upn="${alias}@${DOMAIN}"
  uid=$(az ad user list --filter "userPrincipalName eq '$upn'" --query "[0].id" -o tsv)
  if [ -z "$uid" ]; then
    # random password, never stored; reset it when you need to sign in as this user
    uid=$(az ad user create --display-name "$display" --user-principal-name "$upn" \
      --password "$(openssl rand -base64 24)Aa1!" \
      --force-change-password-next-sign-in true --query id -o tsv)
    echo "created: $upn"
  else
    echo "exists:  $upn"
  fi
  add_member "$group" "$uid"
done

me_id=$(az ad user show --id "$ME" --query id -o tsv)
echo "platform admin: $ME"
add_member sg-ado-platform-admins "$me_id"