# Highly Available Kubernetes Cluster Preparation

## Overview

Keepalived and HAProxy together give the Kubernetes API a single, highly available endpoint. Keepalived runs on all three nodes and uses VRRP to elect one owner of the virtual IP (VIP). That owner is chosen by the configured priorities. If it fails, another node takes over the VIP automatically.

The VIP is used as the API endpoint, so `kubectl`, kubelets and controllers always connect to one address regardless of which node holds it. HAProxy runs on every node and load balances requests arriving at the VIP across all three kube-apiservers. It also health-checks each API server and stops sending traffic to any that aren't ready. Without it, the VIP holder would only reach its own API server, and a failure there would leave the endpoint unusable even though the VIP was still up.

In this setup, all three nodes are both control-plane and worker nodes. The VIP stays reachable while any node is up, but the cluster itself needs etcd quorum, so it tolerates the loss of only one node.

## Installing Components

1. Install Keepalived & HAProxy

2. Reboot to apply the packages to the image

```bash
sudo rpm-ostree install keepalived haproxy
systemctl reboot
```

## Keepalived Configuration

1. Rename the original configuration for backup purposes.

2. Edit `/etc/keepalived/keepalived.conf` 

```bash
sudo mv /etc/keepalived/keepalived.conf /etc/keepalived/keepalived.conf.bck
```

```yaml
global_defs {
    router_id LVS_DEVEL
    enable_script_security
    script_user root
}

vrrp_script check_apiserver {
    script "/etc/keepalived/check_apiserver.sh"
    interval 3
    weight -2
    fall 10
    rise 2
}

vrrp_instance VI_1 {
    state MASTER
    interface eth0
    virtual_router_id 51
    priority 101
    authentication {
        auth_type PASS
        auth_pass 42
    }
    virtual_ipaddress {
        10.78.32.3/24
    }
    track_script {
        check_apiserver
    }
}
```

## Health script (identical on all 3 nodes)

`/etc/keepalived/check_apiserver.sh`, then `chmod +x` it.

```bash
#!/bin/sh
curl -sfk --max-time 2 https://localhost:8443/readyz -o /dev/null || exit 1
```

```bash
sudo chmod +x /etc/keepalived/check_apiserver.sh
```

## keepalived: node 2 (10.78.32.5)

Same file, with these two lines changed:

```yaml
state BACKUP    
priority 100
```

## keepalived: node 3 (10.78.32.6)

Same file, with these two lines changed:

```yaml
state BACKUP    
priority 99
```

## Start and Enable the service on all nodes

```bash
sudo systemctl enable --now keepalived.service
```

## HAProxy Configuration

1. Rename the original configuration for backup purposes

2. Edit `/etc/haproxy/haproxy.cfg`

3. Verify the configuration

4. Enable SELinux Boolean Values for HAProxy

5. Start and Enable the service

```bash
sudo mv /etc/haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg.bck
```

```yaml
global
    log         stdout format raw local0
    chroot      /var/lib/haproxy
    maxconn     4000
    user        haproxy
    group       haproxy
    stats socket /var/lib/haproxy/stats
    ssl-default-bind-ciphers PROFILE=SYSTEM
    ssl-default-server-ciphers PROFILE=SYSTEM

defaults
    mode                    tcp
    log                     global
    option                  tcplog
    option                  dontlognull
    option                  redispatch
    retries                 3
    timeout queue           1m
    timeout connect         10s
    timeout client          10m
    timeout server          10m
    timeout check           10s
    maxconn                 3000

frontend apiserver
    bind *:8443
    mode tcp
    option tcplog
    default_backend apiserverbackend

backend apiserverbackend
    mode tcp
    balance roundrobin
    option httpchk
    http-check connect ssl
    http-check send meth GET uri /readyz
    http-check expect status 200
    server kube-node-01.compute.internal 10.78.32.4:6443 check verify none inter 3s fall 3 rise 2
    server kube-node-02.compute.internal 10.78.32.5:6443 check verify none inter 3s fall 3 rise 2
    server kube-node-03.compute.internal 10.78.32.6:6443 check verify none inter 3s fall 3 rise 2
```

```bash
haproxy -c -f /etc/haproxy/haproxy.cfg
```

```bash
sudo setsebool -P haproxy_connect_any 1
```

```bash
sudo systemctl enable --now haproxy.service
```

## Sanity Check

From node 1, run `curl -k https://10.78.32.3:8443`. An empty reply or connection reset is expected at this point, because HAProxy is up but every backend is still DOWN. Connection refused means HAProxy isn't listening or the VIP isn't on this node. A timeout means the VIP or the network has a problem.

### Notes

- `check` turns on health checking, using the `httpchk` rules from the backend.

- `verify none` skips certificate verification on the TLS health check. The API server's cert isn't signed by a CA HAProxy knows.

- `inter 3s` runs a check every 3 seconds.

- `fall 3` marks the server DOWN after 3 consecutive failures.

- `rise 2` marks it UP again after 2 consecutive successes.

#### Why choose /readyz over /healthz?

`/readyz` is stricter. It reports whether the API server is ready to serve traffic, so a node drops out of rotation as soon as it's unready. That includes during startup or when an etcd check fails. `/healthz` is the older, coarser endpoint. Upstream Kubernetes has deprecated it in favour of the more specific `/livez` and `/readyz`, though it still works. The kubeadm HA documentation's example uses `/healthz`. This runbook uses `/readyz` instead, since `/healthz` is deprecated upstream and `/readyz` is the recommended readiness probe.

#### Why is every HAProxy backend DOWN?

Before `kubeadm init`, every HAProxy backend is DOWN, so the health check fails on all nodes. After `kubeadm init` has run with `--control-plane-endpoint` pointing at the VIP, HAProxy should then show the backends as UP. To follow HAProxy's state changes, run `sudo journalctl -u haproxy.service -f`, or use `-e` to jump to the latest entries.

