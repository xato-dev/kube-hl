# Hyper-V Lab Build

This document describes the Hyper-V infrastructure for the three-node Kubernetes lab and how to build it with the included PowerShell script.

Next: [Fedora install](02-fedora-install.md)

## What gets built

```mermaid
flowchart LR
    Internet((Internet))
    subgraph Host["Hyper-V host"]
        NAT["nat-proj-kubernetes<br/>10.78.32.0/24"]
        GW["vEthernet (vsw-proj-kubernetes)<br/>10.78.32.1"]
        subgraph VSW["vsw-proj-kubernetes (Internal)"]
            N1["kube-node-01<br/>10.78.32.4"]
            N2["kube-node-02<br/>10.78.32.5"]
            N3["kube-node-03<br/>10.78.32.6"]
        end
    end
    N1 --- GW
    N2 --- GW
    N3 --- GW
    GW --- NAT --- Internet
```

| Resource | Name | Detail |
| :--- | :--- | :--- |
| Virtual switch | `vsw-proj-kubernetes` | Internal switch |
| Host gateway | `vEthernet (vsw-proj-kubernetes)` | `10.78.32.1/24` |
| NAT network | `nat-proj-kubernetes` | `10.78.32.0/24`, outbound internet for the VMs |
| Virtual machines | `kube-node-01` to `kube-node-03` | Generation 2 |

The script builds the Hyper-V side only. It does not install or configure Kubernetes.

## Virtual machine spec

| Setting | Value |
| :--- | :--- |
| Generation | 2 (UEFI) |
| vCPU | 4 |
| Memory | 8 GB, static (Dynamic Memory off) |
| Boot disk | 64 GB VHDX at `<VM path>\<name>\Virtual Hard Disks\<name>.vhdx` |
| Installer | Fedora Server netinst ISO, set as first boot device |
| Secure Boot | On, Microsoft UEFI Certificate Authority template |
| Integration services | Guest Service Interface enabled |
| Network adapter | Connected to `vsw-proj-kubernetes`, MAC address spoofing on |
| Checkpoints | Production, automatic checkpoints off |
| Start / stop action | Start: Nothing. Stop: ShutDown |

## Planned node addressing

The Internal switch has no DHCP, so the IP addresses are set during the OS install (see [Fedora install](02-fedora-install.md)).

| Node | IP address | Gateway | DNS |
| :--- | :--- | :--- | :--- |
| kube-node-01 | 10.78.32.4/24 | 10.78.32.1 | 1.1.1.1, 9.9.9.9, 208.67.222.222 |
| kube-node-02 | 10.78.32.5/24 | 10.78.32.1 | 1.1.1.1, 9.9.9.9, 208.67.222.222 |
| kube-node-03 | 10.78.32.6/24 | 10.78.32.1 | 1.1.1.1, 9.9.9.9, 208.67.222.222 |

## Requirements

- Windows with the Hyper-V role and PowerShell module.
- An elevated PowerShell session (the script has `#Requires -RunAsAdministrator`).
- The Fedora Server netinst ISO at the path set in `$isopath`.
- No other NAT network on the host. Windows allows one, so check `Get-NetNat` first (Docker and WSL can create one).

## Build the lab

The script is [`scripts/auto-create-hv.ps1`](../scripts/auto-create-hv.ps1). Its usage notes are in [`scripts/auto-create-hv-readme.md`](../scripts/auto-create-hv-readme.md).

1. Edit the variables at the top of the script.

   | Variable | Purpose |
   | :--- | :--- |
   | `$vmpath` | VM storage root, read from `Get-VMHost` |
   | `$isopath` | Fedora installer ISO attached to each VM |
   | `$nodes` | VM names to create |
   | `$vswname`, `$natname` | Switch and NAT names |
   | `$vswnatprefix`, `$vswgateway`, `$vswprefixlength` | Lab subnet, host gateway IP and prefix length |

2. Open an elevated PowerShell session and run the script:

   ```powershell
   .\scripts\auto-create-hv.ps1
   ```

3. Check the result:

   ```powershell
   Get-VMSwitch -Name vsw-proj-kubernetes
   Get-NetNat -Name nat-proj-kubernetes
   Get-NetIPAddress -InterfaceAlias "vEthernet (vsw-proj-kubernetes)"
   Get-VM kube-node-* | Select-Object Name, State, ProcessorCount, MemoryStartup
   ```

4. Connect to each VM and install Fedora using [Fedora install](02-fedora-install.md).

5. After the OS is installed, detach the ISO:

   ```powershell
   Get-VMDvdDrive -VMName kube-node-01 | Set-VMDvdDrive -Path $null
   ```

## How the script behaves

- **Re-runnable:** Existing switches, NATs and VMs are skipped.
- **Stops on errors:** `$ErrorActionPreference` is `Stop`. If a run fails part way, remove the half-built VM and its folder, or use `-Revert`, then run again.
- **Starts the VMs:** Each VM is started as soon as it is created.
- **Single-run safety:** A normal run never deletes anything.

## Tear down

```powershell
# Preview what would be removed (deletes nothing)
.\scripts\auto-create-hv.ps1 -Revert -WhatIf

# Remove everything (prompts for each removal)
.\scripts\auto-create-hv.ps1 -Revert
```

Revert removes the VMs, then the VM folders, then the NAT, then the switch. It only touches the names in the config section.

> Revert is permanent. It deletes each VM folder including the VHDX, so all data on the nodes is lost.

## Troubleshooting

| Symptom | Check |
| :--- | :--- |
| `ISO not found` | Path in `$isopath` is wrong or the drive is not mounted |
| `New-NetNat` fails | Another NAT exists. Run `Get-NetNat` and remove or reuse it |
| VM does not boot the installer | Secure Boot template must be Microsoft UEFI Certificate Authority for Linux |
| No internet from a VM | Check the static IP, gateway `10.78.32.1`, DNS and `Get-NetNat` |
| Script stopped part way | Remove the partial VM and its folder, or run `-Revert`, then re-run |

Next: [Fedora install](02-fedora-install.md)
