#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for command in terraform aws docker curl python3; do
  command -v "$command" >/dev/null || { echo "Install $command first"; exit 1; }
done
terraform version
aws sts get-caller-identity
docker version
region=ap-south-1
ip="$(curl -4fsS --max-time 15 https://checkip.amazonaws.com | tr -d '[:space:]')"
python3 -c 'import ipaddress,sys; ipaddress.IPv4Address(sys.argv[1])' "$ip"
printf 'export TF_VAR_region=%q\nexport TF_VAR_viewer_cidr=%q\nexport AWS_DEFAULT_REGION=%q\n' "$region" "$ip/32" "$region" > .local-env
echo "Mumbai region; access restricted to $ip/32. Run source .local-env"
