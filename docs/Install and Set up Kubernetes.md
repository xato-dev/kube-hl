# Environment Details

| Component                   | Version                  |
| :-------------------------- | :----------------------- |
| Operating System            | Fedora 45 Server Edition |
| Container Runtime Interface | CRI-O                    |
| Kubernetes Client           | v1.37                    |
| Kubernetes Server           | v1.37                    |

## Configuring Fedora 45 Server Edition

| Category      | Setting                  | Configuration                                                                                                                                                   |
| :------------ | :----------------------- | :-------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Localisation  | Keyboard                 | English (UK)                                                                                                                                                    |
| Localisation  | Language Support         | English (United Kingdom)                                                                                                                                        |
| Localisation  | Time & Date              | Time zone: Europe/London<br>NTP servers:<br>- 162.159.200.1<br>- 162.159.200.123                                                                                |
| User Settings | Root Account             | Disabled                                                                                                                                                        |
| User Settings | User Creation            | User name: `sysadmin`<br>Password: `<your-password>`                                                                                                            |
| System        | Network & Host Name      | IP address: `10.78.32.4`<br>Netmask: `24`<br>Gateway: `10.78.32.1`<br>DNS servers: `9.9.9.9,1.1.1.1,208.67.222.222`<br>Host name: `kube-node-01.compute.internal` |
| System        | Installation Destination | Custom partition scheme:<br>- EFI partition: `/boot/efi` (600 MiB)<br>- XFS boot: `/boot` (1 GiB)<br>- XFS root: `/` (64 GB)                                    |
| Software      | Installation Source      | Closest mirror                                                                                                                                                  |
| Software      | Software Selection       | Fedora Custom Operating System<br>Add-on: Guest Agents (if running in a VM)                                                                                     |

## Firewall Exceptions

### Control Plane Nodes

| Protocol | Direction | Port Range | Purpose                 | Used By              |
| :------- | :-------- | :--------- | :---------------------- | :------------------- |
| TCP      | Inbound   | 6443       | Kubernetes API server   | All                  |
| TCP      | Inbound   | 2379-2380  | etcd server client API  | kube-apiserver, etcd |
| TCP      | Inbound   | 10250      | Kubelet API             | Self, Control plane  |
| TCP      | Inbound   | 10259      | kube-scheduler          | Self                 |
| TCP      | Inbound   | 10257      | kube-controller-manager | Self                 |

### Worker Nodes

| Protocol | Direction | Port Range  | Purpose           | Used By              |
| :------- | :-------- | :---------- | :---------------- | :------------------- |
| TCP      | Inbound   | 10250       | Kubelet API       | Self, Control plane  |
| TCP      | Inbound   | 10256       | kube-proxy        | Self, Load balancers |
| TCP      | Inbound   | 30000-32767 | NodePort Services | All                  |
| UDP      | Inbound   | 30000-32767 | NodePort Services | All                  |

## Post Install Configuration

```bash
# Remove the default zram swap generator
sudo dnf remove zram-generator-defaults -y

# Enable IP forwarding for both IP stacks
printf '%s\n' 'net.ipv4.ip_forward=1' 'net.ipv6.conf.all.forwarding=1' | sudo tee /etc/sysctl.d/99-kubernetes.conf >/dev/null && sudo sysctl --system

# Configure the firewall for control plane and worker nodes
sudo firewall-cmd --permanent --add-port={6443/tcp,2379-2380/tcp,10250/tcp,10259/tcp,10257/tcp,10256/tcp,30000-32767/tcp,30000-32767/udp}
sudo firewall-cmd --permanent --add-source=10.78.32.0/24
sudo firewall-cmd --reload

# Reboot the node
sudo reboot
```

## Installing and Configuring Kubernetes Components

```bash
# Install kubelet, kubectl, kubeadm, CRI-O, cri-tools and Helm
sudo dnf install -y kubelet kubectl kubeadm cri-o1.37 cri-tools1.37 helm

# Enable and start the CRI-O container runtime
sudo systemctl enable --now crio.service

# Enable the kubelet service (it starts during kubeadm init)
sudo systemctl enable kubelet

# Dry run the cluster creation and investigate any issues
sudo kubeadm init \
  --pod-network-cidr "10.244.0.0/16" \
  --service-dns-domain "kubernetes.internal" \
  --control-plane-endpoint "10.78.32.4:6443" \
  --dry-run

# Initialise the cluster if there are no errors
sudo kubeadm init \
  --pod-network-cidr "10.244.0.0/16" \
  --service-dns-domain "kubernetes.internal" \
  --control-plane-endpoint "10.78.32.4:6443"
```

## Post Cluster Initialisation

```bash
# Configure kubeconfig
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# Confirm the cluster connection
kubectl get pods -A -o wide
```

## Notes

### Adding a control plane node

Joining another control plane node requires re-running the certificate upload. This copies the existing certificates so the new node can authenticate against the cluster API.

1. On an existing control plane node, generate the full join command:

   ```bash
   kubeadm token create --print-join-command --certificate-key $(sudo kubeadm init phase upload-certs --upload-certs | sed -n '3p')
   ```

2. Prepare the new node using the earlier steps, up to (but not including) cluster creation. Then run the command from step 1 on it.
