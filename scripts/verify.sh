#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source .local-env
case "${1:-}" in part1-single|part2-split|part3-ecs) part="$1";; *) exit 1;; esac
terraform -chdir="$part" output
url="$(terraform -chdir="$part" output -raw frontend_url)"
backend="$(terraform -chdir="$part" output -raw backend_url)"
for i in {1..60}; do
  if curl -fsS --max-time 8 "$url/health" >/dev/null && curl -fsS --max-time 8 "$url/api" >/dev/null; then break; fi
  echo "Waiting for application ($i/60)"; sleep 10
done
echo "Frontend: $url"
curl -fsS "$url/health"; echo
echo "Backend API: $backend/api"
curl -fsS "$backend/api"; echo
FRONTEND_URL="$url" python3 scripts/smoke_test.py
if [[ "$part" == part3-ecs ]]; then
  aws ecs describe-services --cluster tf-workshop-cluster --services tf-workshop-backend tf-workshop-frontend --query 'services[].{Name:serviceName,Status:status,Desired:desiredCount,Running:runningCount}' --output table
fi
