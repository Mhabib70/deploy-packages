#!/usr/bin/env bash
# ============================================================
# rollback.sh — برگشت سریع به تصویر قبلی (روی سرور اجرا کنید)
#   bash rollback.sh                ← آخرین تگ backup-pre را برمی‌گرداند
#   bash rollback.sh <tag>          ← تگ مشخص، مثل vodda-bashar:backup-pre-20261226-0930
# ============================================================
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck disable=SC1091
source ./deploy.env

TAG="${1:-}"
if [ -z "${TAG}" ]; then
  TAG="$(docker images vodda-bashar --format '{{.Repository}}:{{.Tag}}' | grep 'backup-pre' | head -1 || true)"
  if [ -z "${TAG}" ]; then echo "✖ هیچ تگ backup-pre پیدا نشد — با docker images vodda-bashar ببینید"; exit 1; fi
fi
echo "→ برگشت به ${TAG} ..."
docker tag "${TAG}" "${IMAGE_PROD}"
cd "${HOST_ROOT}"
docker compose -f "${COMPOSE_FILE}" up -d bashar 2>&1 | tail -2
sleep 8
code="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${CONTAINER_PORT}/api/bootstrap" --max-time 8 || echo 000)"
[ "${code}" = "200" ] && echo "✔ rollback موفق — سرویس سالم (200)" || echo "✖ سرویس بعد از rollback سالم نیست (کد ${code}) — لاگ را ببینید: docker logs $(docker ps -q --filter name=bashar)"
