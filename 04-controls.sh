#!/usr/bin/env bash
# Controls for 03-repro.sh. Neither should report A's address:
#  1. unique-name: a Gateway in B with no same-named Gateway/Service in A -> status stays empty, "address pending".
#  2. no-remote-secret: B's istiod does not watch A -> same Gateway name as A, status stays empty.
# usage: ./04-controls.sh [iterations=2] [watch_seconds=45]
set -euo pipefail; cd "$(dirname "$0")"; source env.sh
N=${1:-2}; W=${2:-45}
k() { kubectl --kubeconfig "$@"; }
mkdir -p out
echo "### control 1: unique Gateway name in $B"
GW=ingress-$B ./03-repro.sh "$N" "$W"
k "$KCB" -n istio-ingress delete gateway "ingress-$B" --ignore-not-found >/dev/null
echo "### control 2: no remote secret for $A on $B"
k "$KCB" -n istio-system get secret "istio-remote-secret-$A" -o yaml > "out/remote-secret-$A.yaml"
k "$KCB" -n istio-system delete secret "istio-remote-secret-$A"
trap 'k "$KCB" apply -f "out/remote-secret-$A.yaml" >/dev/null && echo "remote secret restored"' EXIT
sleep 15
SKIP_A=1 ./03-repro.sh "$N" "$W" || true
