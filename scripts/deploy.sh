#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
target=${1:?qa o production}
service=${2:?servicio}
image=${3:?imagen local versionada}
cluster=${CLUSTER:-kambista}
context="kind-$cluster"
[[ $(kubectl config current-context) == "$context" ]] || { echo "Se esperaba $context" >&2; exit 1; }
scripts/render.sh "$target" "$service" "$image"
kind load docker-image "$image" --name "$cluster"
k=(kubectl --context "$context" -n "reports-$target")
kubectl --context "$context" apply -f .artifacts/namespace.yaml
"${k[@]}" apply --dry-run=server --validate=strict -f .artifacts/rendered.yaml
"${k[@]}" apply -f .artifacts/rendered.yaml
"${k[@]}" rollout status statefulset/mongodb --timeout=240s
"${k[@]}" rollout status "deployment/$service" --timeout=240s
actual=$("${k[@]}" get deployment "$service" -o jsonpath='{.spec.template.spec.containers[0].image}')
[[ $actual == "$image" ]] || { echo "Imagen inesperada: $actual" >&2; exit 1; }
"${k[@]}" get pods,svc,endpointslices
