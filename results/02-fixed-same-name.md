# Repro: Gateway `istio-ingress/ingress` in c4 (2026-12-18 16:05 +07)

- istiod image on c4: `192.168.32.103:5050/istio/pilot:1.31.3-gwstatusfix`
- Multi-primary with remote secrets, clusters c3 and c4, network lan
- c3: Gateway `istio-ingress/ingress` status.addresses = `192.168.32.236`
- c4: no LoadBalancer address pool while watching, so `ingress-istio` stays `<pending>`
- Remote secrets on c4: secret/istio-remote-secret-c3

## Run 1

| t (s) | c4 Service `ingress-istio` | c4 Gateway status.addresses | c4 Programmed |
|---|---|---|---|
| 0.3 | <pending> | none | AddressNotAssigned: Assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80, but failed to ass |

c4 istiod registry when status first got an address: `n/a`

c4 istiod registry for `ingress-istio.istio-ingress.svc.cluster.local` at t=45s (B LB still pending):

```json
[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.106.233.86"]},"clusterExternalAddresses":null}]
```

After c4 LB assigned (`192.168.32.246`): status.addresses = `192.168.32.246`

**Run 1: c4 status held c3's address while pending: no**

## Run 2

| t (s) | c4 Service `ingress-istio` | c4 Gateway status.addresses | c4 Programmed |
|---|---|---|---|
| 0.4 | <pending> | none | AddressNotAssigned: Assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80, but failed to ass |

c4 istiod registry when status first got an address: `n/a`

c4 istiod registry for `ingress-istio.istio-ingress.svc.cluster.local` at t=45s (B LB still pending):

```json
[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.98.198.21"]},"clusterExternalAddresses":null}]
```

After c4 LB assigned (`192.168.32.246`): status.addresses = `192.168.32.246`

**Run 2: c4 status held c3's address while pending: no**

## Run 3

| t (s) | c4 Service `ingress-istio` | c4 Gateway status.addresses | c4 Programmed |
|---|---|---|---|
| 0.4 | <pending> | none | AddressNotAssigned: Assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80, but failed to ass |

c4 istiod registry when status first got an address: `n/a`

c4 istiod registry for `ingress-istio.istio-ingress.svc.cluster.local` at t=45s (B LB still pending):

```json
[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.106.23.175"]},"clusterExternalAddresses":null}]
```

After c4 LB assigned (`192.168.32.246`): status.addresses = `192.168.32.246`

**Run 3: c4 status held c3's address while pending: no**

## Result: 0/3 runs reported c3's address (192.168.32.236) on c4's Gateway
