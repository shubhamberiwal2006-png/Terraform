#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source .local-env
backend="$(terraform -chdir=ecr output -raw backend_repository)"
frontend="$(terraform -chdir=ecr output -raw frontend_repository)"
registry="${backend%%/*}"
aws ecr get-login-password --region "$TF_VAR_region" | docker login --username AWS --password-stdin "$registry"
for app in backend frontend; do
  if [[ "$app" == backend ]]; then repo="$backend"; else repo="$frontend"; fi
  docker build --platform linux/amd64 -t "$repo:1.0" "app/$app"
  docker push "$repo:1.0"
  aws ecr describe-images --repository-name "${repo#*/}" --image-ids imageTag=1.0 --region "$TF_VAR_region" --query 'imageDetails[].{Tags:imageTags,Digest:imageDigest}' --output table
done
docker logout "$registry"
