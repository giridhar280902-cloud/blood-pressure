#!/bin/sh

set -eu

mkdir -p reports/security

cid=''
tmp=''

cleanup() {
    if [ -n "$cid" ]; then
        docker rm -f "$cid" >/dev/null 2>&1 || true
    fi

    if [ -n "$tmp" ]; then
        rm -f "$tmp"
    fi
}

trap cleanup EXIT

case "$1" in

    dependency)

        test -s target/blood-pressure.jar

        cid=$(docker create \
            -v bp-trivy-cache:/root/.cache/ \
            "$TRIVY_IMAGE" \
            fs \
            --offline-scan \
            --scanners vuln \
            --severity HIGH,CRITICAL \
            --exit-code 42 \
            --format table \
            /tmp)

        docker cp target/blood-pressure.jar \
            "$cid:/tmp/blood-pressure.jar"

        report=reports/security/dependency-gate.txt
        ;;

    image)

        tmp=$(mktemp)

        docker save -o "$tmp" \
            "$IMAGE_REPO:$IMAGE_TAG"

        cid=$(docker create \
            -v bp-trivy-cache:/root/.cache/ \
            "$TRIVY_IMAGE" \
            image \
            --offline-scan \
            --input /tmp/image.tar \
            --scanners vuln \
            --severity HIGH,CRITICAL \
            --exit-code 42 \
            --format table)

        docker cp "$tmp" "$cid:/tmp/image.tar"

        report=reports/security/container-gate.txt
        ;;

    *)
        exit 2
        ;;
esac

docker start -a "$cid" > "$report" 2>&1 || true

cat "$report"

state=$(docker inspect -f '{{.State.Status}}' "$cid")

[ "$state" = exited ] || exit 3

rc=$(docker inspect -f '{{.State.ExitCode}}' "$cid")

exit "$rc"