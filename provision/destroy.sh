#!/usr/bin/env bash
#
# Tear down everything provision/create.sh created: the instance, its Elastic
# IP, and the security group. The domain's DNS record is left alone.

set -euo pipefail

REGION="${REGION:-us-east-1}"
NAME="satyyam-analytics"
SG_NAME="satyyam-analytics-sg"

cd "$(dirname "$0")/.."
[[ -f config.env ]] && source config.env

aws() { command aws --region "$REGION" "$@"; }

INSTANCE_ID="${INSTANCE_ID:-$(aws ec2 describe-instances \
	--filters "Name=tag:Name,Values=$NAME" --query 'Reservations[].Instances[].InstanceId' --output text)}"

if [[ -n "${INSTANCE_ID// }" ]]; then
	echo "==> Terminating instance(s): $INSTANCE_ID"
	# shellcheck disable=SC2086
	aws ec2 terminate-instances --instance-ids $INSTANCE_ID >/dev/null
	aws ec2 wait instance-terminated --instance-ids $INSTANCE_ID
fi

ALLOC_ID="${ALLOC_ID:-$(aws ec2 describe-addresses \
	--filters "Name=tag:Name,Values=$NAME" --query 'Addresses[0].AllocationId' --output text 2>/dev/null || true)}"
if [[ -n "${ALLOC_ID:-}" && "$ALLOC_ID" != "None" ]]; then
	echo "==> Releasing Elastic IP $ALLOC_ID"
	aws ec2 release-address --allocation-id "$ALLOC_ID" >/dev/null || true
fi

SG_ID="${SG_ID:-$(aws ec2 describe-security-groups --filters Name=group-name,Values="$SG_NAME" \
	--query 'SecurityGroups[0].GroupId' --output text 2>/dev/null || true)}"
if [[ -n "${SG_ID:-}" && "$SG_ID" != "None" ]]; then
	echo "==> Deleting security group $SG_ID"
	aws ec2 delete-security-group --group-id "$SG_ID" >/dev/null || true
fi

echo "Done."
