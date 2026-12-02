# Calico CNI - Error creating, updating resource: Internal error occurred: failed calling webhook

## Environment

- Fedora CoreOS 45

## Issue

- After configuring the Tigera Operator from Project Calico, commands like `kubectl get tigerastatus` display an error in creating / updating certain resources.

```bash
core@kube-node-01:~$ kubectl get tigerastatus
NAME                AVAILABLE   PROGRESSING   DEGRADED   SINCE   MESSAGE
apiserver           False       False         True       22s     Error creating / updating resource: Internal error occurred: failed calling webhook "tiered-rbac.api.projectcalico.org": failed to call webhook: Post "https://calico-webhooks.calico-system.svc:443/rbac?timeout=5s": context deadline exceeded
calico                                        True               Error creating / updating resource: Internal error occurred: failed calling webhook "tiered-rbac.api.projectcalico.org": failed to call webhook: Post "https://calico-webhooks.calico-system.svc:443/rbac?timeout=5s": context deadline exceeded
goldmane            False       False         True       22s     Error creating / updating resource: Internal error occurred: failed calling webhook "tiered-rbac.api.projectcalico.org": failed to call webhook: Post "https://calico-webhooks.calico-system.svc:443/rbac?timeout=5s": context deadline exceeded
ippools             True        False         False      22s     All objects available
kubeproxy-monitor   True        False         False      22s     All objects available
tiers               True        False         False      22s     All objects available
whisker             False       False         True       22s     Error creating / updating resource: Internal error occurred: failed calling webhook "tiered-rbac.api.projectcalico.org": failed to call webhook: Post "https://calico-webhooks.calico-system.svc:443/rbac?timeout=5s": context deadline exceeded
```

## Resolution

The **Installation** resource **default** from the Calico setup needs to be edited so that the flexVolumePath is created / modified in a writable location.

1. Edit the default resource created by Calico

```bash
kubectl edit installation default
```

2. Find the line containing the below

```bash
flexVolumePath: /usr/libexec/kubernetes/kubelet-plugins/volume/exec/
```

3. Change this to the following

```bash
flexVolumePath: /opt/libexec/kubernetes/kubelet-plugins/volume/exec/
```

4. Save and Quit (Nano: CTRL+S & CTRL+W  |  Vim :wq!)

5. Watch the deployment get fixed, the end result should look like this:

```bash
core@kube-node-01:~$ kubectl get tigerastatus
NAME                AVAILABLE   PROGRESSING   DEGRADED   SINCE   MESSAGE
apiserver           True        False         False      21m     All objects available
calico              True        False         False      16m     All objects available
goldmane            True        False         False      21m     All objects available
ippools             True        False         False      22m     All objects available
kubeproxy-monitor   True        False         False      22m     All objects available
tiers               True        False         False      22m     All objects available
whisker             True        False         False      21m     All objects available
```

**Note:** This is not an issue relating to either Fedora or Calico, simply a misconfiguration in the components when the setup is being performed.

## Root Cause

Calico creates an **Installation** resource in Kubernetes which is titled **default**, this can be found by doing `kubectl get installation default -o yaml` for a detailed overview of the configuration. This file is generated to configure cluster wide settings so when the configuration cannot be completed due to a read only path, this error appears. /usr is an immutable read-only directory in CoreOS however, /opt is not and can be used for this use case.

## Diagnostic Steps

**The following steps demonstrate how this error was found and fixed**

1. Run `kubectl get pods -n calico-system -o wide`

2. Perform a `kubectl -n calico-system describe calico-node-<uuid>`

3. Scroll down to the Events and see the error

```bash
# Find the pod name
kubectl get pods -n calico-system -o wide

# Describe the pod
kubectl -n calico-system describe calico-node-9bwj6

```

```yaml
Events:
Type     Reason       Age                  From               Message
----     ------       ----                 ----               -------
Normal   Scheduled    6m14s                default-scheduler  Successfully assigned calico-system/calico-node-9bwj6 to kube-node-01.compute.internal
Warning  FailedMount  2s (x11 over 6m14s)  kubelet            MountVolume.SetUp failed for volume "flexvol-driver-host" : mkdir /usr/libexec/kubernetes: read-only file system
```

Error: `MountVolume.SetUp failed for volume "flexvol-driver-host" : mkdir /usr/libexec/kubernetes: read-only file system` demonstrates the problem and how to solve above.

