# Repro: Gateway `istio-ingress/ingress` in c4 (2026-12-18 16:02 +07)

- istiod image on c4: `docker.io/istio/pilot:1.31.3`
- Multi-primary with remote secrets, clusters c3 and c4, network lan
- c3: Gateway `istio-ingress/ingress` status.addresses = `192.168.32.236`
- c4: no LoadBalancer address pool while watching, so `ingress-istio` stays `<pending>`
- Remote secrets on c4: secret/istio-remote-secret-c3

## Run 1

| t (s) | c4 Service `ingress-istio` | c4 Gateway status.addresses | c4 Programmed |
|---|---|---|---|
| 0.2 | absent | 192.168.32.236 | Programmed: Resource programmed, assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80 |
| 1.2 | <pending> | 192.168.32.236 | AddressNotAssigned: Assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80, but failed to ass |

c4 istiod registry when status first got an address: `[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.106.178.223"]},"clusterExternalAddresses":null}]`

c4 istiod registry for `ingress-istio.istio-ingress.svc.cluster.local` at t=45s (B LB still pending):

```json
[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.106.178.223"]},"clusterExternalAddresses":null}]
```

After c4 LB assigned (`192.168.32.246`): status.addresses = `192.168.32.246`

**Run 1: c4 status held c3's address while pending: yes**

## Run 2

| t (s) | c4 Service `ingress-istio` | c4 Gateway status.addresses | c4 Programmed |
|---|---|---|---|
| 1.0 | <pending> | 192.168.32.236 | AddressNotAssigned: Assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80, but failed to ass |

c4 istiod registry when status first got an address: `[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.109.61.2"]},"clusterExternalAddresses":null}]`

c4 istiod registry for `ingress-istio.istio-ingress.svc.cluster.local` at t=45s (B LB still pending):

```json
[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.109.61.2"]},"clusterExternalAddresses":null}]
```

After c4 LB assigned (`192.168.32.246`): status.addresses = `192.168.32.246`

**Run 2: c4 status held c3's address while pending: yes**

## Run 3

| t (s) | c4 Service `ingress-istio` | c4 Gateway status.addresses | c4 Programmed |
|---|---|---|---|
| 0.3 | <pending> | 192.168.32.236 | Programmed: Resource programmed, assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80 |
| 1.3 | <pending> | 192.168.32.236 | AddressNotAssigned: Assigned to service(s) ingress-istio.istio-ingress.svc.cluster.local:80, but failed to ass |

c4 istiod registry when status first got an address: `[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.110.6.156"]},"clusterExternalAddresses":null}]`

c4 istiod registry for `ingress-istio.istio-ingress.svc.cluster.local` at t=45s (B LB still pending):

```json
[{"clusterVIPs":{"c3":["10.98.141.180"],"c4":["10.110.6.156"]},"clusterExternalAddresses":null}]
```

After c4 LB assigned (`192.168.32.246`): status.addresses = `192.168.32.246`

**Run 3: c4 status held c3's address while pending: yes**

## Result: 3/3 runs reported c3's address (192.168.32.236) on c4's Gateway
