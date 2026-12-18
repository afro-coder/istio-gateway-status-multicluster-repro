#!/usr/bin/env bash
# Download the upstream istioctl release for this machine and verify its sha256. ~1 min.
set -euo pipefail; cd "$(dirname "$0")"; source env.sh
[ -x "$ISTIOCTL" ] && { "$ISTIOCTL" version --remote=false; exit 0; }
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) P=osx-arm64 ;; Darwin-x86_64) P=osx ;;
  Linux-x86_64) P=linux-amd64 ;; Linux-aarch64|Linux-arm64) P=linux-arm64 ;;
  *) echo "unsupported platform $(uname -s)-$(uname -m)"; exit 1 ;;
esac
T=istio-$ISTIO_VERSION-$P.tar.gz U=https://github.com/istio/istio/releases/download/$ISTIO_VERSION/$T
mkdir -p .dl && cd .dl
curl -fsSLO "$U" && curl -fsSLO "$U.sha256"
if command -v sha256sum >/dev/null; then sha256sum -c "$T.sha256"; else shasum -a 256 -c "$T.sha256"; fi
tar xzf "$T" && "$ISTIOCTL" version --remote=false
