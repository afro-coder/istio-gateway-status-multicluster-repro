#!/usr/bin/env bash
# MetalLB on both clusters. Only A gets an address pool now. B gets none, so B's LoadBalancer Services stay
# <pending>; 03-repro.sh adds B's pool after each watch window. ~2 min.
# Skip this if your clusters already have LoadBalancer support, but then B's LB must stay pending on its own.
set -euo pipefail; cd "$(dirname "$0")"; source env.sh; mkdir -p out
for k in "$KCA" "$KCB"; do
  kubectl --kubeconfig "$k" apply -f "https://raw.githubusercontent.com/metallb/metallb/$METALLB/config/manifests/metallb-native.yaml" >/dev/null
  kubectl --kubeconfig "$k" label ns metallb-system pod-security.kubernetes.io/enforce=privileged --overwrite >/dev/null
  # Single-node clusters: control-plane nodes are labeled exclude-from-external-load-balancers; ignore it.
  kubectl --kubeconfig "$k" -n metallb-system get ds speaker -o jsonpath='{.spec.template.spec.containers[0].args}' | grep -q ignore-exclude-lb || \
    kubectl --kubeconfig "$k" -n metallb-system patch ds speaker --type=json \
      -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--ignore-exclude-lb"}]'
  kubectl --kubeconfig "$k" -n metallb-system rollout status deploy/controller --timeout=180s
  kubectl --kubeconfig "$k" -n metallb-system rollout status ds/speaker --timeout=180s
done
# Retry while MetalLB's webhook starts; fail on any other error (e.g. a pool that already covers these IPs).
for i in $(seq 1 24); do
  POOL=$A_LB envsubst < manifests/metallb-pool.tmpl.yaml | kubectl --kubeconfig "$KCA" apply -f - >/dev/null 2>out/pool.err && break
  grep -q "webhook" out/pool.err && ! grep -q "denied the request" out/pool.err || { cat out/pool.err; exit 1; }
  [ "$i" = 24 ] && { cat out/pool.err; exit 1; }; sleep 5
done
kubectl --kubeconfig "$KCB" -n metallb-system delete ipaddresspool repro --ignore-not-found >/dev/null
echo "pool on $A only ($A_LB)"
