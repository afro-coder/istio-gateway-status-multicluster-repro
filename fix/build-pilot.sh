#!/usr/bin/env bash
# Build an istiod image = upstream istio/pilot:$ISTIO_VERSION with pilot-discovery rebuilt from source plus
# gateway-status-local-external-address.patch, and push it. Needs git, go, crane. ~5 min.
#
# usage: REGISTRY=registry.example.com ./fix/build-pilot.sh
#   ARCH=amd64 (default) or arm64, matching your nodes. Use INSECURE=1 for a plain-HTTP registry.
# Then set PILOT_IMAGE in env.sh to the printed image and re-run ./02-istio.sh.
set -euo pipefail; cd "$(dirname "$0")/.."; source env.sh
: "${REGISTRY:?set REGISTRY, e.g. REGISTRY=registry.example.com}"
ARCH=${ARCH:-amd64}; TAG=$ISTIO_VERSION-gwstatusfix; IMG=$REGISTRY/istio/pilot:$TAG
SRC=out/istio-$ISTIO_VERSION
[ -d "$SRC" ] || git clone -q --depth 1 --branch "$ISTIO_VERSION" https://github.com/istio/istio.git "$SRC"
git -C "$SRC" apply --check ../../fix/gateway-status-local-external-address.patch 2>/dev/null && \
  git -C "$SRC" apply ../../fix/gateway-status-local-external-address.patch
(cd "$SRC" && go test ./pilot/pkg/config/kube/gatewaycommon/ -run TestResolveGatewayInstancesExternalAddresses)
rm -rf out/rootfs && (cd "$SRC" && CGO_ENABLED=0 GOOS=linux GOARCH=$ARCH go build -trimpath \
  -ldflags "-s -w -X istio.io/istio/pkg/version.buildVersion=$TAG" \
  -o ../rootfs/usr/local/bin/pilot-discovery ./pilot/cmd/pilot-discovery)
tar -C out/rootfs -cf out/layer.tar usr
crane append --platform "linux/$ARCH" -b "docker.io/istio/pilot:$ISTIO_VERSION" -f out/layer.tar -t "$IMG" ${INSECURE:+--insecure}
echo "PILOT_IMAGE=$IMG"
