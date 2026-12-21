#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source .local-env
case "${1:-}" in
  part1-single|part2-split|ecr|part3-ecs) part="$1";;
  *) echo "Usage: bash scripts/init.sh part1-single|part2-split|ecr|part3-ecs"; exit 1;;
esac
bucket="$(terraform -chdir=bootstrap output -raw bucket)"
terraform -chdir="$part" init -reconfigure -backend-config="bucket=$bucket" -backend-config="key=$part/terraform.tfstate" -backend-config="region=$TF_VAR_region" -backend-config="encrypt=true" -backend-config="use_lockfile=true"
terraform -chdir="$part" validate
