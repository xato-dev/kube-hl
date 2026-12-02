# Kubernetes Node Prep

Kubernetes-specific preparation, done on every node. When this is finished the node is ready for `kubeadm`, which makes it a good point to snapshot or clone.

Previous: [Fedora install](02-fedora-install.md) | Next: [Cluster bootstrap](04-cluster-bootstrap.md)

## Environment

| Component                   | Version |
| :-------------------------- | :------ |
| Container Runtime Interface | CRI-O   |
| Kubernetes                  | v1.37   |

## Firewall exceptions

All three nodes are control plane and worker nodes, so each node needs both sets of ports.

### Control plane

| Protocol | Direction | Port Range | Purpose                 | Used By              |
| :------- | :-------- | :--------- | :---------------------- | :------------------- |
| TCP      | Inbound   | 6443       | Kubernetes API server   | All                  |
| TCP      | Inbound   | 2379-2380  | etcd server client API  | kube-apiserver, etcd |
| TCP      | Inbound   | 10250      | Kubelet API             | Self, Control plane  |
| TCP      | Inbound   | 10259      | kube-scheduler          | Self                 |
| TCP      | Inbound   | 10257      | kube-controller-manager | Self                 |

### Worker

| Protocol | Direction | Port Range  | Purpose           | Used By              |
| :------- | :-------- | :---------- | :---------------- | :------------------- |
| TCP      | Inbound   | 10250       | Kubelet API       | Self, Control plane  |
| TCP      | Inbound   | 10256       | kube-proxy        | Self, Load balancers |
| TCP      | Inbound   | 30000-32767 | NodePort Services | All                  |
| UDP      | Inbound   | 30000-32767 | NodePort Services | All                  |

The CNI plugin needs extra ports. They are covered in the CNI doc.

## OS configuration

```bash
# Remove the default zram swap generator
sudo dnf remove zram-generator-defaults -y

# Enable IP forwarding for both IP stacks
printf '%s\n' 'net.ipv4.ip_forward=1' 'net.ipv6.conf.all.forwarding=1' | sudo tee /etc/sysctl.d/99-kubernetes.conf >/dev/null && sudo sysctl --system

# Configure the firewall for control plane and worker nodes
sudo firewall-cmd --permanent --add-port={6443/tcp,2379-2380/tcp,10250/tcp,10259/tcp,10257/tcp,10256/tcp,30000-32767/tcp,30000-32767/udp}
sudo firewall-cmd --permanent --add-source=10.78.32.0/24
sudo firewall-cmd --reload
```

### Name resolution

The nodes use host names that no DNS server knows about, so add them to `/etc/hosts` on every node:

```bash
sudo tee -a /etc/hosts >/dev/null <<'EOF'
10.78.32.4 kube-node-01.compute.internal kube-node-01
10.78.32.5 kube-node-02.compute.internal kube-node-02
10.78.32.6 kube-node-03.compute.internal kube-node-03
EOF
```

Reboot so the zram change takes effect:

```bash
sudo reboot
```

Check that swap is off after the reboot:

```bash
swapon --show   # should print nothing
free -h
```

## Install Kubernetes components

```bash
# Install kubelet, kubectl, kubeadm, CRI-O, cri-tools and Helm
sudo dnf install -y kubelet kubectl kubeadm cri-o1.37 cri-tools1.37 helm

# Enable and start the CRI-O container runtime
sudo systemctl enable --now crio.service

# Enable the kubelet service (it starts during kubeadm init)
sudo systemctl enable kubelet
```

Check the runtime and versions:

```bash
systemctl is-active crio
kubeadm version -o short
crictl --runtime-endpoint unix:///var/run/crio/crio.sock info | head
```

Previous: [Fedora install](02-fedora-install.md) | Next: [Cluster bootstrap](04-cluster-bootstrap.md)
