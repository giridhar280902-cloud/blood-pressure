#!/bin/sh
set -eu
NS=bp-azure-demo
mkdir -p reports
live=$(kubectl -n "$NS" get svc bp-live -o jsonpath='{.spec.selector.app}')
preview=$(kubectl -n "$NS" get svc bp-preview -o jsonpath='{.spec.selector.app}')
case "$live:$preview" in bp-blue:bp-green|bp-green:bp-blue) ;; *) echo 'Invalid initial selectors'; exit 1;; esac
patch() { kubectl -n "$NS" patch svc "$1" --type merge -p "{\"spec\":{\"selector\":{\"app\":\"$2\"}}}"; }
restore() { patch bp-live "$live"; patch bp-preview "$preview"; }
check() {
  svc=$1; color=${2#bp-}; tries=0
  while [ "$tries" -lt 12 ]; do
    if response=$(kubectl -n "$NS" exec route-check -- curl -fsSi --connect-timeout 5 --max-time 10 "http://$svc/actuator/health" 2>&1) &&
       printf '%s\n' "$response" | tr -d '\r' | grep -iq "^X-Pressure-Environment: $color$" &&
       printf '%s\n' "$response" | grep -q '"status":"UP"'; then
       printf '%s -> %s\n%s\n' "$svc" "$color" "$response"; return 0
    fi
    tries=$((tries+1)); sleep 2
  done
  printf 'Routing check failed: %s expected %s\n%s\n' "$svc" "$color" "$response" >&2
  return 1
}
cleanup() {
  rc=$?
  trap - EXIT INT TERM
  if [ "$rc" -ne 0 ]; then
    restore || echo 'WARNING: manual rollback required' >&2
    cat reports/azure-routing-demo.txt >&2 || true
  fi
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
{
  echo 'RESTRICTED AZURE ROUTING DEMO ONLY — existing images; no candidate release'
  echo 'Before switch'; check bp-live "$live"; check bp-preview "$preview"
  patch bp-live "$preview"; patch bp-preview "$live"
  echo 'After switch'; check bp-live "$preview"; check bp-preview "$live"
  restore
  echo 'After rollback'; check bp-live "$live"; check bp-preview "$preview"
} > reports/azure-routing-demo.txt 2>&1
cat reports/azure-routing-demo.txt
