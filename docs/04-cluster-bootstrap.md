# Cluster Bootstrap

Creates the cluster on the first node, then joins the other two as control plane nodes.

Previous: [Kubernetes node prep](03-kubernetes-node-prep.md)

## Known limitation

The control plane endpoint is `10.78.32.4:6443`, which is node 1. Stacked etcd gives you three members, but if node 1 goes down the other nodes lose the endpoint they use to reach the API. A virtual IP or DNS name would fix this and is a planned improvement.

## Initialise the cluster (kube-node-01 only)

Cluster settings live in [`yaml/kube-init.yaml`](../yaml/kube-init.yaml) so they are version-controlled. Copy it to the node, then run:

```bash
# Dry run and investigate any issues
sudo kubeadm init --config kube-init.yaml --dry-run

# Initialise the cluster if there are no errors
sudo kubeadm init --config kube-init.yaml --upload-certs
```

Key settings from the file:

| Setting | Value |
| :--- | :--- |
| Control plane endpoint | `10.78.32.4:6443` |
| Pod subnet | `10.244.0.0/16` |
| Service subnet | `10.96.0.0/12` |
| Cluster DNS domain | `kubernetes.internal` |
| Cgroup driver | `systemd` |
| CRI socket | `unix:///var/run/crio/crio.sock` |
| Control plane taint | Removed (`taints: null`), so workloads can run on every node |
| Kubelet serving certificates | Requested through the API (`serverTLSBootstrap: true`) |

## Configure kubectl

```bash
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

## Approve kubelet serving certificates

Because `serverTLSBootstrap` is on, each kubelet requests a serving certificate that must be approved. Until then, `kubectl logs` and `kubectl exec` fail.

```bash
kubectl get csr
kubectl certificate approve <csr-name>
```

Repeat after each new node joins.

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

4. Approve the new node's certificate requests (see above).

5. Joined control plane nodes get the control plane taint, so remove it to allow workloads:

   ```bash
   kubectl taint nodes --all node-role.kubernetes.io/control-plane-
   ```

The certificate key expires after two hours. If it has expired, run step 1 again.

Previous: [Kubernetes node prep](03-kubernetes-node-prep.md)
