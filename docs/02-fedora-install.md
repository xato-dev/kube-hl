# Fedora 45 Install

Base OS install for each node. Nothing here is Kubernetes-specific.

Previous: [Hyper-V lab build](01-hyperv-lab-build.md) | Next: [Kubernetes node prep](03-kubernetes-node-prep.md)

## Environment

| Component        | Value                    |
| :--------------- | :----------------------- |
| Operating System | Fedora 45 Server Edition |

## Installer settings

Boot each VM from the Fedora Server netinst ISO attached by the Hyper-V script and use these settings.

| Category      | Setting                  | Configuration                                                                                                                         |
| :------------ | :----------------------- | :------------------------------------------------------------------------------------------------------------------------------------ |
| Localisation  | Keyboard                 | English (UK)                                                                                                                          |
| Localisation  | Language Support         | English (United Kingdom)                                                                                                              |
| Localisation  | Time & Date              | Time zone: Europe/London<br>NTP servers:<br>- 162.159.200.1<br>- 162.159.200.123                                                      |
| User Settings | Root Account             | Disabled                                                                                                                              |
| User Settings | User Creation            | User name: `sysadmin`<br>Password: choose a strong password (never commit it)                                                         |
| System        | Network & Host Name      | IP address, host name: see [per-node values](#per-node-values)<br>Netmask: `24`<br>Gateway: `10.78.32.1`<br>DNS servers: `9.9.9.9,1.1.1.1,208.67.222.222` |
| System        | Installation Destination | Custom partition scheme:<br>- EFI partition: `/boot/efi` (600 MiB)<br>- XFS boot: `/boot` (1 GiB)<br>- XFS root: `/` (remaining space, about 62 GiB) |
| Software      | Installation Source      | Closest mirror                                                                                                                        |
| Software      | Software Selection       | Fedora Custom Operating System<br>Add-on: Guest Agents (if running in a VM)                                                           |

## Per-node values

| Node         | IP address | Host name                     |
| :----------- | :--------- | :---------------------------- |
| kube-node-01 | 10.78.32.4 | kube-node-01.compute.internal |
| kube-node-02 | 10.78.32.5 | kube-node-02.compute.internal |
| kube-node-03 | 10.78.32.6 | kube-node-03.compute.internal |

## After the install

1. Reboot into the installed system.
2. On the Hyper-V host, detach the ISO so the VM does not boot the installer again:

   ```powershell
   Get-VMDvdDrive -VMName kube-node-01 | Set-VMDvdDrive -Path $null
   ```

3. Log in as `sysadmin` and check networking:

   ```bash
   ip -br addr
   ping -c 3 10.78.32.1
   ping -c 3 1.1.1.1
   ```

4. Update the system:

   ```bash
   sudo dnf upgrade -y
   ```

Previous: [Hyper-V lab build](01-hyperv-lab-build.md) | Next: [Kubernetes node prep](03-kubernetes-node-prep.md)
