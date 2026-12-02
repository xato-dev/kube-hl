# Cluster Bootstrap

Creates the cluster on the first node, then joins the other two as control plane nodes.

Previous: [Kubernetes node prep](03-kubernetes-node-prep.md)

## Known limitation

The control plane endpoint is `10.78.32.4:6443`, which is node 1. Stacked etcd gives you three members, but if node 1 goes down the other nodes lose the endpoint they use to reach the API. A virtual IP or DNS name would fix this and is a planned improvement.

## Initialise the cluster (kube-node-01 only)

The cluster is created with command-line flags for now. A config file may replace this later.

```bash
# Initialise a dry run cluster creation & investigate any issues that show up
sudo kubeadm init --pod-network-cidr "10.244.0.0/16" --service-dns-domain "kubernetes.internal" --control-plane-endpoint "10.78.32.4:6443" --dry-run

# Initialise the cluster if no errors occur
sudo kubeadm init --pod-network-cidr "10.244.0.0/16" --service-dns-domain "kubernetes.internal" --control-plane-endpoint "10.78.32.4:6443"
```

| Flag | Value | Purpose |
| :--- | :--- | :--- |
| `--pod-network-cidr` | `10.244.0.0/16` | Pod IP range handed to the CNI |
| `--service-dns-domain` | `kubernetes.internal` | Cluster DNS domain (instead of `cluster.local`) |
| `--control-plane-endpoint` | `10.78.32.4:6443` | Address that nodes use to reach the API server |

Other settings use the kubeadm defaults, such as the service subnet (`10.96.0.0/12`) and the systemd cgroup driver. kubeadm detects CRI-O as the container runtime because it is the only one installed.

Save the `kubeadm join` commands printed at the end of a successful run.

## Configure kubectl

```bash
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

## Allow workloads on the control plane

All three nodes are control plane and worker nodes, but kubeadm taints control plane nodes so that normal pods do not run on them. Remove the taint:

```bash
kubectl taint nodes --all node-role.kubernetes.io/control-plane-
```

## Confirm the cluster

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide
```

The node shows `NotReady` and CoreDNS stays `Pending` until a CNI is installed.

## Join the other control plane nodes

Complete [Fedora install](02-fedora-install.md) and [Kubernetes node prep](03-kubernetes-node-prep.md) on the new node first.

1. On a working control plane node, upload the certificates and note the certificate key:

   ```bash
   sudo kubeadm init phase upload-certs --upload-certs
   ```

   The key is the last line of the output.

2. Print a join command:

   ```bash
   kubeadm token create --print-join-command
   ```

3. On the new node, run that command with the control plane options added:

   ```bash
   sudo kubeadm join 10.78.32.4:6443 --token <token> \
     --discovery-token-ca-cert-hash sha256:<hash> \
     --control-plane --certificate-key <certificate-key>
   ```

4. Joined control plane nodes get the control plane taint, so remove it again to allow workloads:

   ```bash
   kubectl taint nodes --all node-role.kubernetes.io/control-plane-
   ```

The certificate key expires after two hours. If it has expired, run step 1 again.

Previous: [Kubernetes node prep](03-kubernetes-node-prep.md)
