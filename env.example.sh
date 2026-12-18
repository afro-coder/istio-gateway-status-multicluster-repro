# Copy to env.sh and edit. Sourced by every script.
export ISTIO_VERSION=1.31.3                 # upstream release used for istioctl and (by default) istiod
export GWAPI=v1.6.3                         # Gateway API CRDs
export METALLB=v0.15.3

# Two clusters. Each cluster's API server must be reachable from the other cluster's istiod pods.
# A = existing cluster, B = cluster where the new Gateway is created and whose LoadBalancer stays pending.
export A=cluster1 KCA=$HOME/.kube/cluster1.kubeconfig
export B=cluster2 KCB=$HOME/.kube/cluster2.kubeconfig

# MetalLB address pools (free IPs on the node network). A gets its pool at install time; B gets its pool only
# after the watch window, to simulate a slow cloud LoadBalancer controller.
export A_LB=192.168.1.240-192.168.1.243
export B_LB=192.168.1.244-192.168.1.247

export MESH=mesh1 NET=network1

# Optional: istiod image to test a fix, e.g. registry.example.com/istio/pilot:1.31.3-fix (see fix/README.md).
export PILOT_IMAGE=${PILOT_IMAGE:-}

export ISTIO_DIR=$PWD/.dl/istio-$ISTIO_VERSION ISTIOCTL=$PWD/.dl/istio-$ISTIO_VERSION/bin/istioctl
