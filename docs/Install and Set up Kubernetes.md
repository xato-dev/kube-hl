---
type: 'Runbook'
collections: 'Certified Kubernetes Administrator'
title: Install and Set up Kubernetes
---

# Environment Details

| Component                   | Version                  |
| :-------------------------- | :----------------------- |
| Operating System            | Fedora 45 Server Edition |
| Container Runtime Interface | CRI-O                    |
| Kubernetes Client           | v1.37                    |
| Kubernetes Server           | v1.37                    |

## Configuring Fedora 45 Server Edition

| Category      | Setting                               | Configuration                                         | Additional Configuration                                                                   |
| :------------ | :------------------------------------ | :---------------------------------------------------- | :----------------------------------------------------------------------------------------- |
| Localisation  | Keyboard                              | English (UK)                                          |                                                                                            |
|               | Language Support                      | English (United Kingdom)                              |                                                                                            |
|               | Time & Date                           | Europe/London time zone                               | Configure NTP: ​- 162.159.200.1 ​- 162.159.200.123                                         |
| User Settings | Root Account                          | Root account is disabled                              |                                                                                            |
| User Creation | User name ​Password ​Confirm Password | sysadmin ​Password123 ​Password123                    |                                                                                            |
| System        | Network & Host Name                   | ​IP Address ​Netmask ​Gateway ​DNS servers ​Host Name | ​10.78.32.4 ​24 ​10.78.23.1 ​9.9.9.9,1.1.1.1,208.67.222.222 ​kube-node-01.compute.internal |
|               | Installation Destination              | Custom Partition Scheme                               | EFI Partition - /boot/efi (600M) ​XFS Boot - /boot (1G) ​XFS Root - / (64GB)               |
| Software      | Installation Source                   | Closest Mirror                                        |                                                                                            |
|               | Software Selection                    | Fedora Custom Operating System                        | Guest Agents (If under vm)                                                                 |

## Firewall Exceptions

#### Control Plane Nodes

| Protocol | Direction | Port Range | Purpose                 | Used By              |
| :------- | :-------- | :--------- | :---------------------- | :------------------- |
| TCP      | Inbound   | 6443       | Kubernetes API server   | All                  |
| TCP      | Inbound   | 2379-2380  | etcd server client API  | kube-apiserver, etcd |
| TCP      | Inbound   | 10250      | Kubelet API             | Self, Control plane  |
| TCP      | Inbound   | 10259      | kube-scheduler          | Self                 |
| TCP      | Inbound   | 10257      | kube-controller-manager | Self                 |

#### Worker Nodes

| Protocol | Direction | Port Range  | Purpose           | Used By              |
| :------- | :-------- | :---------- | :---------------- | :------------------- |
| TCP      | Inbound   | 10250       | Kubelet API       | Self, Control plane  |
| TCP      | Inbound   | 10256       | kube-proxy        | Self, Load balancers |
| TCP      | Inbound   | 30000-32767 | NodePort Services | All                  |
| UDP      | Inbound   | 30000-32767 | NodePort Services | All                  |

## Post Install Configurations

```bash
# Remove ZRAM Default Generator
sudo dnf remove zram-generator-defaults -y

# Set IP Forwarding for both IP Stacks
printf '%s\n' 'net.ipv4.ip_forward=1' 'net.ipv6.conf.all.forwarding=1' | sudo tee /etc/sysctl.d/99-kubernetes.conf >/dev/null && sudo sysctl --system

# Configure Firewall for Control Plane & Worker Nodes
sudo firewall-cmd --permanent --add-port={6443/tcp,2379-2380/tcp,10250/tcp,10259/tcp,10257/tcp,10256/tcp,30000-32767/tcp,30000-32767/udp}
sudo firewall-cmd --permanent --add-source=10.78.32.0/24
sudo firewall-cmd --reload

# Reboot the node
sudo reboot
```

## Installing & Configuring Kubernetes Components

```bash
# Install kubelet, kubectl, kubeadm, cri-o cri-tools
sudo dnf install -y kubelet kubectl kubeadm cri-o1.37 cri-tools1.37 helm

# Enable & Start CRI-O Container Runtime Interface
sudo systemctl enable --now crio.service

# Enable the Kubelet service (This gets started during kubeadm init)
sudo systemctl enable kubelet

# Initialise a dry run cluster creation & investigate any issues that show up
sudo kubeadm init --pod-network-cidr "10.244.0.0/16" --service-dns-domain "kubernetes.internal" --control-plane-endpoint "10.78.32.4:6443" --dry-run

# Initialise the cluster if no errors occur
sudo kubeadm init --pod-network-cidr "10.244.0.0/16" --service-dns-domain "kubernetes.internal" --control-plane-endpoint "10.78.32.4:6443"
```

[kubeadm init](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-init/)[kubeadm init - Notes](https://app.capacities.io/267f2222-5b23-47fe-a2e4-f91a77de4753/ad7679ea-6036-42f9-a9c7-83fa7696e751)

## Post Cluster Initialisation

```bash
# Configure kubeconfig
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# Confirm Cluster Connection
kubectl get pods -A -o wide
```

## Notes

Adding a control plane node to a cluster requires a re-run of the certificate uploads. This process only copies the existing certificates for the new node to use and authenticate against the cluster API. 

1. Execute the below command on an existing control plane to get the full command:

```bash
kubeadm token create --print-join-command --certificate-key $(sudo kubeadm init phase upload-certs --upload-certs | sed -n '3p')
```

2. Copy this onto the new node utilising the previous steps up to the cluster creation then provide the output of this command to the new control plane.

