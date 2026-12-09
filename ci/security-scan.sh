#!/bin/sh
set -eu
mkdir -p reports/security
cid=''
tmp=''
cleanup() {
    if [ -n "$cid" ]; then docker rm -f "$cid" >/dev/null 2>&1 || true; fi
    if [ -n "$tmp" ]; then rm -rf "$tmp"; fi
}
trap cleanup EXIT
case "$1" in
    dependency)
        test -s target/blood-pressure.jar
        tmp=$(mktemp -d)
        cp target/blood-pressure.jar "$tmp/"
        cid=$(docker create -v bp-trivy-cache:/root/.cache/ "$TRIVY_IMAGE" \
            rootfs --offline-scan --scanners vuln --pkg-types library \
            --severity HIGH,CRITICAL --exit-code 42 --format table /scan)
        docker cp "$tmp" "$cid:/scan"
        report=reports/security/dependency-gate.txt
        ;;
    image)
        tmp=$(mktemp -d)
        docker save -o "$tmp/image.tar" "$IMAGE_REPO:$IMAGE_TAG"
        cid=$(docker create -v bp-trivy-cache:/root/.cache/ "$TRIVY_IMAGE" \
            image --offline-scan --input /tmp/image.tar --scanners vuln \
            --severity HIGH,CRITICAL --exit-code 42 --format table)
        docker cp "$tmp/image.tar" "$cid:/tmp/image.tar"
        report=reports/security/container-gate.txt
        ;;
    *) exit 2 ;;
esac
docker start -a "$cid" > "$report" 2>&1 || true
cat "$report"
[ "$(docker inspect -f '{{.State.Status}}' "$cid")" = exited ] || exit 3
rc=$(docker inspect -f '{{.State.ExitCode}}' "$cid")
case "$rc" in
    0|42)
        # Fail closed if the Java analyzer did not actually run.
        if ! grep -Fq '[jar] Detecting vulnerabilities' "$report"; then
            echo 'ERROR: Java dependency analysis not detected; refusing to pass the gate.' >&2
            exit 3
        fi
        ;;
esac
exit "$rc"
