#!/bin/sh
# Scan disposable copies; do not mount Jenkins home or Docker socket in scanners.
set -eu
mkdir -p reports/security
cid=''
tmp=''
cleanup() {
    if [ -n "$cid" ]; then docker rm -f "$cid" >/dev/null 2>&1 || true; fi
    if [ -n "$tmp" ]; then rm -f "$tmp"; fi
}
trap cleanup EXIT
case "$1" in
    dependency)
        cid=$(docker create -v bp-trivy-cache:/root/.cache/ "$TRIVY_IMAGE" fs --scanners vuln --severity HIGH,CRITICAL --exit-code 42 --format table /tmp)
        docker cp pom.xml "$cid:/tmp/pom.xml"
        report=reports/security/dependency-gate.txt
        ;;
    image)
        tmp=$(mktemp)
        docker save -o "$tmp" "$IMAGE_REPO:$IMAGE_TAG"
        cid=$(docker create -v bp-trivy-cache:/root/.cache/ "$TRIVY_IMAGE" image --input /tmp/image.tar --scanners vuln --severity HIGH,CRITICAL --exit-code 42 --format table)
        docker cp "$tmp" "$cid:/tmp/image.tar"
        report=reports/security/container-gate.txt
        ;;
    *) exit 2 ;;
esac
# Preserve both the scanner exit status and console evidence.
docker start -a "$cid" > "$report" 2>&1 || true
cat "$report"
state=$(docker inspect -f '{{.State.Status}}' "$cid")
[ "$state" = exited ] || exit 3
rc=$(docker inspect -f '{{.State.ExitCode}}' "$cid")
exit "$rc"
