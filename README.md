# kube-hl

A three-node, highly available Kubernetes homelab built on Hyper-V with Fedora 45 and CRI-O. I'm documenting the build as I study for the Certified Kubernetes Administrator (CKA) exam.

![Status](https://img.shields.io/badge/status-in%20progress-yellow)
![Kubernetes](https://img.shields.io/badge/kubernetes-kubeadm-326CE5)
![OS](https://img.shields.io/badge/os-Fedora%2045-51A2DA)
![Runtime](https://img.shields.io/badge/runtime-CRI--O-orange)

## Goals

- Build a repeatable multi-node cluster from scratch with kubeadm.
- Document each step, decision and fault so it can be reproduced.
- Practise CKA topics on a real HA cluster: etcd backup and restore, upgrades, RBAC, networking and troubleshooting.

## Architecture

```mermaid
flowchart TB
    subgraph Host["Minisforum AI X1 Pro - Hyper-V (NAT 10.78.32.0/24)"]
        VIP["API endpoint VIP<br/>10.78.32.10 (TBC)"]
        N1["kube-node-01<br/>10.78.32.4<br/>control plane + worker"]
        N2["kube-node-02<br/>10.78.32.5<br/>control plane + worker"]
        N3["kube-node-03<br/>10.78.32.6<br/>control plane + worker"]
        VIP --- N1
        VIP --- N2
        VIP --- N3
    end
```

## Lab at a glance

| Item | Value |
|---|---|
| Host | Minisforum AI X1 Pro-370 (Ryzen AI 9 HX 370, 64 GB RAM, 512 GB NVMe) |
| Hypervisor | Hyper-V, internal switch with NAT |
| Nodes | 3x Fedora 45 VMs (4 vCPU, 8 GB RAM, 64 GB disk each) |
| Topology | Stacked etcd, all nodes control plane + worker |
| Runtime | CRI-O, systemd cgroup driver |
| Network | 10.78.32.0/24, DNS 1.1.1.1 / 9.9.9.9 / 208.67.222.222 |
| CNI | TBC |

Full details are in [docs/00-lab-overview.md](docs/00-lab-overview.md).

## Documentation

| Step | Doc |
|---|---|
| 0 | [Lab overview and spec](docs/00-lab-overview.md) |
| 1 | [Hyper-V networking](docs/01-hyperv-networking.md) |
| 2 | [Fedora node prep](docs/02-fedora-node-prep.md) |
| 3 | [kubeadm bootstrap](docs/03-kubeadm-bootstrap.md) |
| - | [Troubleshooting](docs/troubleshooting.md) |

## Progress

- [x] Lab design and spec
- [ ] Hyper-V NAT network and VM template
- [ ] Fedora node prep (swap, SELinux, firewalld, CRI-O)
- [ ] kubeadm HA bootstrap
- [ ] CNI installed
- [ ] etcd snapshot and restore
- [ ] Cluster upgrade
- [ ] CKA module notes

## Repository layout
