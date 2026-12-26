#!/usr/bin/env bash
# Step 3a: VM Scale Set for ephemeral Azure Pipelines agents (starts at 0 machines)
set -euo pipefail

RG="rg-devsecops-agents"
LOCATION="canadacentral"
VMSS="vmss-ado-agents"
NSG="nsg-ado-agents"
SKU="Standard_B2s"
TAGS="project=devsecops-lab owner=halimat purpose=ado-agents"

az group create --name "$RG" --location "$LOCATION" --tags $TAGS -o none

# Network security group with NO inbound rules: agents only make outbound calls
az network nsg create --resource-group "$RG" --name "$NSG" --tags $TAGS -o none

az vmss create \
  --resource-group "$RG" --name "$VMSS" \
  --image Ubuntu2204 --vm-sku "$SKU" \
  --instance-count 0 \
  --orchestration-mode Uniform \
  --upgrade-policy-mode manual \
  --disable-overprovision \
  --single-placement-group false \
  --platform-fault-domain-count 1 \
  --load-balancer "" \
  --public-ip-per-vm \
  --nsg "$NSG" \
  --storage-sku StandardSSD_LRS \
  --admin-username azureadmin \
  --authentication-type ssh --generate-ssh-keys \
  --custom-data scripts/agent/cloud-init.yaml \
  --tags $TAGS \
  --query "vmss.{name:name, sku:sku.name, capacity:sku.capacity}" -o table