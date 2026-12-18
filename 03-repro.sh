#!/usr/bin/env bash
# Reproduce: a managed Gateway in cluster B gets cluster A's LoadBalancer address in status.addresses while
# B's own LoadBalancer is pending, and keeps it until B's LB is assigned.
#
# usage: ./03-repro.sh [iterations=3] [watch_seconds=45]
#   GW=<name>            Gateway name to create in B (default "ingress", same as in A). 04-controls.sh uses others.
#   SKIP_A=1             do not (re)create the Gateway in A
# Writes results/repro-<GW>-<timestamp>.md
set -euo pipefail; cd "$(dirname "$0")"; source env.sh
N=${1:-3}; W=${2:-45}; GW=${GW:-ingress}; NS=istio-ingress; SVC=$GW-istio
k()      { kubectl --kubeconfig "$@"; }
now()    { perl -MTime::HiRes=time -e 'printf "%.1f\n", time'; }
addr()   { k "$1" -n $NS get gateway "$2" -o jsonpath='{range .status.addresses[*]}{.value}{" "}{end}' 2>/dev/null | xargs; }
lbip()   { k "$1" -n $NS get svc "$2" -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null; }
prog()   { k "$1" -n $NS get gateway "$2" -o jsonpath='{.status.conditions[?(@.type=="Programmed")].reason}: {.status.conditions[?(@.type=="Programmed")].message}' 2>/dev/null | cut -c1-110; }
svcstate() { k "$1" -n $NS get svc "$2" >/dev/null 2>&1 || { echo absent; return; }; ip=$(lbip "$1" "$2"); echo "${ip:-<pending>}"; }
gwyaml() { sed "s/name: ingress,/name: $1,/" manifests/gateway.yaml; }
# What B's istiod has in its merged registry for the hostname: which cluster's external addresses it holds.
registry() {
  k "$KCB" -n istio-system exec deploy/istiod -- pilot-discovery request GET /debug/registryz 2>/dev/null |
    jq -c --arg h "$SVC.$NS.svc.cluster.local" '[.[] | select(.hostname==$h) | {clusterVIPs: .clusterVIPs.Addresses, clusterExternalAddresses: .Attributes.ClusterExternalAddresses.Addresses}]' 2>/dev/null || echo "(registryz unavailable)"
}

for kc in "$KCA" "$KCB"; do k "$kc" create ns $NS --dry-run=client -o yaml | k "$kc" apply -f - >/dev/null; done
A_ADDR=""
if [ -z "${SKIP_A:-}" ]; then
  gwyaml ingress | k "$KCA" apply -f - >/dev/null
  until [ -n "$(addr "$KCA" ingress)" ]; do sleep 2; done
fi
A_ADDR=$(addr "$KCA" ingress || true)

mkdir -p results; out=results/repro-$GW-$(date +%Y%m%d-%H%M%S).md
{
  echo "# Repro: Gateway \`$NS/$GW\` in $B ($(date '+%Y-%m-%d %H:%M %Z'))"
  echo
  echo "- istiod image on $B: \`$(k "$KCB" -n istio-system get deploy istiod -o jsonpath='{.spec.template.spec.containers[0].image}')\`"
  echo "- Multi-primary with remote secrets, clusters $A and $B, network $NET"
  echo "- $A: Gateway \`$NS/ingress\` status.addresses = \`${A_ADDR:-none}\`"
  echo "- $B: no LoadBalancer address pool while watching, so \`$SVC\` stays \`<pending>\`"
  echo "- Remote secrets on $B: $(k "$KCB" -n istio-system get secret -l istio/multiCluster=true -o name 2>/dev/null | xargs echo)"
} | tee "$out"

hits=0
for i in $(seq 1 "$N"); do
  # Reset B: no LB pool, no Gateway, Service gone, istiod has dropped it.
  k "$KCB" -n metallb-system delete ipaddresspool repro --ignore-not-found >/dev/null
  k "$KCB" -n $NS delete gateway "$GW" --ignore-not-found --wait >/dev/null
  until [ "$(svcstate "$KCB" "$SVC")" = absent ]; do sleep 1; done
  sleep 5
  { echo; echo "## Run $i"; echo
    echo "| t (s) | $B Service \`$SVC\` | $B Gateway status.addresses | $B Programmed |"; echo "|---|---|---|---|"; } | tee -a "$out"
  t0=$(now); gwyaml "$GW" | k "$KCB" apply -f - >/dev/null
  last=""; wrong=no; snap=""; end=$(awk -v a="$t0" -v w="$W" 'BEGIN{printf "%.1f", a+w}')
  while awk -v n="$(now)" -v e="$end" 'BEGIN{exit !(n<e)}'; do
    s=$(svcstate "$KCB" "$SVC"); a=$(addr "$KCB" "$GW"); p=$(prog "$KCB" "$GW")
    row="| $s | ${a:-none} | $p |"
    if [ "$row" != "$last" ]; then
      echo "| $(awk -v n="$(now)" -v a="$t0" 'BEGIN{printf "%.1f", n-a}') $row" | tee -a "$out"; last=$row
    fi
    if [ -n "$A_ADDR" ] && [ -n "$a" ] && echo " $a " | grep -q " $A_ADDR "; then wrong=yes; fi
    # First moment status has any address: what does B's istiod hold for the hostname right now?
    if [ -n "$a" ] && [ -z "$snap" ]; then snap="$(registry)"; fi
    sleep 0.5
  done
  { echo; echo "$B istiod registry when status first got an address: \`${snap:-n/a}\`"; } | tee -a "$out"
  { echo; echo "$B istiod registry for \`$SVC.$NS.svc.cluster.local\` at t=${W}s (B LB still pending):"; echo; echo '```json'; registry; echo '```'; } | tee -a "$out"
  # B's LB controller "finishes": give B a pool and watch status converge.
  POOL=$B_LB envsubst < manifests/metallb-pool.tmpl.yaml | k "$KCB" apply -f - >/dev/null
  for _ in $(seq 1 60); do b=$(lbip "$KCB" "$SVC"); [ -n "$b" ] && [ "$(addr "$KCB" "$GW")" = "$b" ] && break; sleep 2; done
  { echo; echo "After $B LB assigned (\`$(lbip "$KCB" "$SVC")\`): status.addresses = \`$(addr "$KCB" "$GW")\`"
    echo; echo "**Run $i: $B status held $A's address while pending: $wrong**"; } | tee -a "$out"
  [ $wrong = yes ] && hits=$((hits+1))
done
{ echo; echo "## Result: $hits/$N runs reported $A's address ($A_ADDR) on $B's Gateway"; } | tee -a "$out"
echo "written: $out"
