#!/usr/bin/env bash
# Remove everything this repro installed (Gateways, Istio, remote secrets, MetalLB). Clusters are left running.
set -euo pipefail; cd "$(dirname "$0")"; source env.sh
for k in "$KCA" "$KCB"; do
  kubectl --kubeconfig "$k" delete ns istio-ingress --ignore-not-found
  "$ISTIOCTL" uninstall -y --purge --kubeconfig "$k" || true
  kubectl --kubeconfig "$k" delete ns istio-system --ignore-not-found
  kubectl --kubeconfig "$k" delete -f "https://raw.githubusercontent.com/metallb/metallb/$METALLB/config/manifests/metallb-native.yaml" --ignore-not-found >/dev/null || true
done
