#!/usr/bin/env bash
set -euo pipefail

ACCOUNT_ID="${1:-}"
REGION="${2:-}"
TAG="${3:-latest}"
TARGET="${4:-all}"
PLATFORM="${DOCKER_PLATFORM:-linux/amd64}"

if [[ -z "${ACCOUNT_ID}" || -z "${REGION}" ]]; then
  echo "Usage: bash deployment/build_and_push_aws_images.sh <aws-account-id> <aws-region> [tag] [target]"
  echo "Targets: all, realtime-api, poomsae-ai, minor-collector, minor-worker"
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REGISTRY="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

create_repo_if_missing() {
  local repo="$1"
  aws ecr describe-repositories --repository-names "${repo}" --region "${REGION}" >/dev/null 2>&1 || \
    aws ecr create-repository --repository-name "${repo}" --region "${REGION}" >/dev/null
}

create_repo_if_missing "poomsae-realtime-api"
create_repo_if_missing "poomsae-ai"
create_repo_if_missing "poomsae-minor-collector"
create_repo_if_missing "poomsae-minor-worker"

aws ecr get-login-password --region "${REGION}" | docker login --username AWS --password-stdin "${REGISTRY}"

cd "${ROOT_DIR}"

build_and_push() {
  local target_name="$1"
  local dockerfile="$2"
  local image_name="$3"
  if [[ "${TARGET}" != "all" && "${TARGET}" != "${target_name}" ]]; then
    return
  fi

  docker buildx build \
    --platform "${PLATFORM}" \
    --provenance=false \
    --sbom=false \
    --push \
    -f "${dockerfile}" \
    -t "${REGISTRY}/${image_name}:${TAG}" \
    .
}

build_and_push "realtime-api" "Dockerfile.realtime_api" "poomsae-realtime-api"
build_and_push "poomsae-ai" "Dockerfile.poomsae_ai" "poomsae-ai"
build_and_push "minor-collector" "Dockerfile.minor_collector_lambda" "poomsae-minor-collector"
build_and_push "minor-worker" "Dockerfile.minor_worker_lambda" "poomsae-minor-worker"

echo "Pushed images:"
if [[ "${TARGET}" == "all" || "${TARGET}" == "realtime-api" ]]; then
  echo "  ${REGISTRY}/poomsae-realtime-api:${TAG}"
fi
if [[ "${TARGET}" == "all" || "${TARGET}" == "poomsae-ai" ]]; then
  echo "  ${REGISTRY}/poomsae-ai:${TAG}"
fi
if [[ "${TARGET}" == "all" || "${TARGET}" == "minor-collector" ]]; then
  echo "  ${REGISTRY}/poomsae-minor-collector:${TAG}"
fi
if [[ "${TARGET}" == "all" || "${TARGET}" == "minor-worker" ]]; then
  echo "  ${REGISTRY}/poomsae-minor-worker:${TAG}"
fi
