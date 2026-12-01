# auto-create-hv.ps1

PowerShell script that builds (and tears down) the Hyper-V infrastructure for a small Kubernetes lab. It creates the virtual switch, NAT and VMs only. It does not install or configure Kubernetes.

## What it creates

- An Internal Hyper-V virtual switch (`vsw-proj-kubernetes`) with a host gateway IP of `10.78.32.1/24`.
- A NAT network (`nat-proj-kubernetes`) for `10.78.32.0/24`, giving the VMs outbound internet access.
- Three Generation 2 VMs (`kube-node-01` to `kube-node-03`), each with:
  - 4 vCPUs and 8 GB static memory (Dynamic Memory off).
  - A 64 GB VHDX at `<VM path>\<name>\Virtual Hard Disks\<name>.vhdx`.
  - The Fedora Server netinst ISO attached and set as first boot device.
  - Secure Boot on, using the Microsoft UEFI Certificate Authority template.
  - Guest Service Interface integration service enabled.
  - MAC address spoofing on.
  - Production checkpoints allowed, automatic checkpoints off.
  - Automatic start action: Nothing. Automatic stop action: ShutDown.

VMs are created powered off.

## Requirements

- Windows with the Hyper-V role and PowerShell module.
- An elevated PowerShell session (the script has `#Requires -RunAsAdministrator`).
- The ISO present at the path in `$isopath`.

## Usage

```powershell
# Build
.\New-K8sLab.ps1

# Preview teardown (deletes nothing)
.\New-K8sLab.ps1 -Revert -WhatIf

# Tear down (prompts for each removal)
.\New-K8sLab.ps1 -Revert
```

`-Revert` is a separate run. It does not build anything, and a normal run never deletes anything.

## Configuration

Edit the variables at the top of the script:

| Variable | Purpose |
|---|---|
| `$vmpath` | VM storage root, read from `Get-VMHost` |
| `$isopath` | Installer ISO attached to each VM |
| `$nodes` | VM names to create |
| `$vswname`, `$natname` | Switch and NAT names |
| `$vswnatprefix`, `$vswgateway`, `$vswprefixlength` | Lab subnet, host gateway IP and prefix length |

## Behaviour

- **Build is re-runnable:** Existing switches, NATs and VMs are skipped.
- **Stops on errors:** `$ErrorActionPreference = 'Stop'`. If a run fails partway, remove the half-built VM and its folder before re-running (or use `-Revert`).
- **Revert order:** VMs, then VM folders, then NAT, then switch. It only touches the names in the config section.
- **Revert is permanent:** It deletes each VM folder including the VHDX, so all data on the nodes is lost.

## Notes

- The Internal switch has no DHCP. Set static IPs in the OS installer: `10.78.32.x/24`, gateway `10.78.32.1`, plus a DNS server.
- Windows allows one NAT network per host. If `New-NetNat` fails, check `Get-NetNat` for an existing one (Docker, WSL and so on).
- After installing the OS, detach the ISO: `Get-VMDvdDrive -VMName <name> | Set-VMDvdDrive -Path $null`.
- Untested on a clean host. Try a single node and `-WhatIf` first.
