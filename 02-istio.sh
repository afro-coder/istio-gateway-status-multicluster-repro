#!/usr/bin/env bash
# Upstream Istio, minimal profile (istiod only), on A and B: same mesh and network, multi-primary via remote
# secrets. No east-west gateway is needed for this bug. Set PILOT_IMAGE in env.sh to install a patched istiod.
# Re-running upgrades in place (e.g. to switch PILOT_IMAGE). ~3 min.
set -euo pipefail; cd "$(dirname "$0")"; source env.sh
IMG=(); [ -n "$PILOT_IMAGE" ] && IMG=(--set "values.pilot.image=$PILOT_IMAGE")
for c in A B; do
  k=KC$c; KC=${!k}; CL=${!c}
  kubectl --kubeconfig "$KC" apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/$GWAPI/standard-install.yaml" >/dev/null
  kubectl --kubeconfig "$KC" create ns istio-system --dry-run=client -o yaml | kubectl --kubeconfig "$KC" apply -f - >/dev/null
  kubectl --kubeconfig "$KC" label ns istio-system topology.istio.io/network="$NET" --overwrite >/dev/null
  "$ISTIOCTL" install -y --kubeconfig "$KC" --set profile=minimal ${IMG[@]+"${IMG[@]}"} \
    --set values.global.meshID="$MESH" --set values.global.multiCluster.clusterName="$CL" --set values.global.network="$NET"
done
# Each istiod watches the other cluster's API server.
"$ISTIOCTL" create-remote-secret --kubeconfig "$KCA" --name "$A" | kubectl --kubeconfig "$KCB" apply -f -
"$ISTIOCTL" create-remote-secret --kubeconfig "$KCB" --name "$B" | kubectl --kubeconfig "$KCA" apply -f -
sleep 10
for k in "$KCA" "$KCB"; do "$ISTIOCTL" --kubeconfig "$k" remote-clusters 2>/dev/null || true; done
for k in "$KCA" "$KCB"; do kubectl --kubeconfig "$k" -n istio-system get deploy istiod -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'; done
