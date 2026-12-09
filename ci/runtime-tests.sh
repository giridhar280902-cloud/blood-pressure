#!/bin/sh
set -eu
mkdir -p reports/playwright reports/performance reports/zap
cid=''
app=''
network=''
pf=''
zvol=''
cleanup() {
    if [ -n "$cid" ]; then docker rm -f "$cid" >/dev/null 2>&1 || true; fi
    if [ -n "$pf" ]; then kill "$pf" 2>/dev/null || true; fi
    if [ -n "$app" ]; then
        docker logs "$app" > reports/runtime-app.log 2>&1 || true
        docker rm -f "$app" >/dev/null 2>&1 || true
    fi
    if [ -n "$zvol" ]; then docker volume rm "$zvol" >/dev/null 2>&1 || true; fi
    if [ -n "$network" ]; then docker network rm "$network" >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT
case "$1" in
    lab)
        network=$(docker network create "bp-lab-check-${BUILD_NUMBER}")
        app=$(docker run -d --network "$network" --network-alias candidate \
            -e SERVER_PORT=8080 -e SERVER_ADDRESS=0.0.0.0 "$IMAGE_REPO:$IMAGE_TAG")
        net="$network"
        url=http://candidate:8080
        # Verify health using a disposable curl container on the isolated network.
        if ! docker run --rm --network "$net" curlimages/curl:latest --fail --silent --show-error --retry 30 --retry-delay 2 --retry-connrefused --max-time 10 "$url/actuator/health"; then
            docker inspect -f '{{.State.Status}} exit={{.State.ExitCode}}' "$app" || true
            docker logs "$app" 2>&1 || true
            exit 7
        fi
        ;;
    preview)
        kubectl port-forward --address 127.0.0.1 svc/bp-preview 18083:80 -n "$NAMESPACE" > preview-forward.log 2>&1 &
        pf=$!
        net=container:jenkins
        url=http://127.0.0.1:18083
        curl --fail --silent --show-error --retry 15 --retry-delay 2 --retry-connrefused --max-time 10 "$url/actuator/health"
        ;;
    *) exit 3 ;;
esac
# Match the browser image to the exact Playwright package lock version.
version=$(docker run --rm -i node:22-bookworm-slim node -e 'process.stdout.write(JSON.parse(require("fs").readFileSync(0,"utf8")).packages["node_modules/@playwright/test"].version)' < e2e/package-lock.json)
case "$version" in ''|*[!0-9.]*) echo 'Invalid Playwright version'; exit 3 ;; esac
cid=$(docker create --init --network "$net" --shm-size=1g -e BASE_URL="$url" -w /tmp "mcr.microsoft.com/playwright:v${version}-noble" sh -c 'npm ci && npx playwright test')
for f in package.json package-lock.json playwright.config.js tests; do docker cp "e2e/$f" "$cid:/tmp/$f"; done
docker start -a "$cid" > reports/playwright/console.txt 2>&1 || true
cat reports/playwright/console.txt
[ "$(docker inspect -f '{{.State.Status}}' "$cid")" = exited ] || exit 3
pw=$(docker inspect -f '{{.State.ExitCode}}' "$cid")
docker cp "$cid:/tmp/reports/junit.xml" reports/playwright/junit.xml || true
docker cp "$cid:/tmp/playwright-report" reports/playwright/html || true
docker cp "$cid:/tmp/test-results" reports/playwright/test-results || true
docker rm "$cid" >/dev/null
cid=''
# k6 preserves thresholds as a release gate; save stdout even on failure.
k6rc=0
docker run --rm -i --network "$net" -e BASE_URL="$url" "$K6_IMAGE" run - < performance/load-test.js > reports/performance/k6-results.txt 2>&1 || k6rc=$?
cat reports/performance/k6-results.txt
# Use a dedicated report volume, not Jenkins home.
zvol=$(docker volume create "bp-zap-report-${BUILD_NUMBER}")
docker run --rm -v "$zvol:/out" alpine:3.22 chown 1000:1000 /out
cid=$(docker create --network "$net" -v "$zvol:/zap/wrk:rw" "$ZAP_IMAGE" zap-baseline.py -t "$url" -m 1 -r zap-report.html -J zap-report.json)
docker start -a "$cid" > reports/zap/console.txt 2>&1 || true
cat reports/zap/console.txt
[ "$(docker inspect -f '{{.State.Status}}' "$cid")" = exited ] || exit 3
zaprc=$(docker inspect -f '{{.State.ExitCode}}' "$cid")
docker cp "$cid:/zap/wrk/zap-report.html" reports/zap/zap-report.html || true
docker cp "$cid:/zap/wrk/zap-report.json" reports/zap/zap-report.json || true
printf '\nPlaywright=%s k6=%s ZAP=%s\n' "$pw" "$k6rc" "$zaprc" | tee reports/runtime-gates.txt
# Exit 20 is reserved for a completed ZAP warning-only scan.
[ "$pw" -eq 0 ] && [ "$k6rc" -eq 0 ] || exit 1
test -s reports/playwright/junit.xml && test -s reports/zap/zap-report.json || exit 3
case "$zaprc" in
    0) exit 0 ;;
    2) exit 20 ;;
    *) exit 1 ;;
esac
