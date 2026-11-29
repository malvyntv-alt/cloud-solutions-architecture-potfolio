#!/usr/bin/env bash
set -euo pipefail
: "${IMAGE_DIGEST:?Set IMAGE_DIGEST to the complete ECR image reference with @sha256.}"
case "$IMAGE_DIGEST" in
  *@sha256:*) ;;
  *) echo "Image must be specified by digest" >&2; exit 1 ;;
esac
helm upgrade --install dispatch helm -n dispatch-staging --create-namespace \
  --set-string image="$IMAGE_DIGEST" --rollback-on-failure --timeout 5m
