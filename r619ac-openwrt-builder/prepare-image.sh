#!/usr/bin/env bash
set -Eeuo pipefail

cd "$(dirname "$0")"

IMAGE_NAME="r619ac-openwrt-builder:22.04"

docker compose down --remove-orphans
docker compose rm -sf builder >/dev/null 2>&1 || true
docker image rm -f "${IMAGE_NAME}" >/dev/null 2>&1 || true
docker compose build builder
