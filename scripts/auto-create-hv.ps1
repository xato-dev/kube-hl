#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [switch]$Revert
)

$ErrorActionPreference = 'Stop'

# --- Config ---
$vmpath          = (Get-VMHost).VirtualMachinePath
$isopath         = 'E:\linux\Fedora-Server-netinst-x86_64-45-1.4.iso'
$nodes           = 'kube-node-01','kube-node-02','kube-node-03'
$vswname         = 'vsw-proj-kubernetes'
$natname         = 'nat-proj-kubernetes'
$vswprefixlength = 24
$vswnatprefix    = '10.78.32.0/24'
$vswgateway      = '10.78.32.1'
$vswtype         = 'Internal'

# =========================== REVERT ===========================
if ($Revert)
{
    foreach ($name in $nodes)
    {
        $vm = Get-VM -Name $name -ErrorAction SilentlyContinue
        if ($vm)
        {
            if ($PSCmdlet.ShouldProcess($name, 'Stop and remove VM'))
            {
                if ($vm.State -ne 'Off')
                { Stop-VM -Name $name -TurnOff -Force
                }
                Remove-VM -Name $name -Force
                Write-Host "Removed VM $name"
            }
        } else
        {
            Write-Warning "VM $name not found, skipping VM removal"
        }

        $vmroot = Join-Path $vmpath $name
        if (Test-Path $vmroot)
        {
            if ($PSCmdlet.ShouldProcess($vmroot, 'Delete VM folder and VHDX files'))
            {
                Remove-Item -Path $vmroot -Recurse -Force
                Write-Host "Deleted $vmroot"
            }
        }
    }

    if (Get-NetNat -Name $natname -ErrorAction SilentlyContinue)
    {
        if ($PSCmdlet.ShouldProcess($natname, 'Remove NAT'))
        {
            Remove-NetNat -Name $natname -Confirm:$false
            Write-Host "Removed NAT $natname"
        }
    }

    if (Get-VMSwitch -Name $vswname -ErrorAction SilentlyContinue)
    {
        if ($PSCmdlet.ShouldProcess($vswname, 'Remove virtual switch'))
        {
            Remove-VMSwitch -Name $vswname -Force
            Write-Host "Removed switch $vswname"
        }
    }

    return
}

# =========================== BUILD ===========================
if (-not (Test-Path $isopath))
{ throw "ISO not found: $isopath"
}
if (-not (Test-Path $vmpath))
{ New-Item -ItemType Directory -Path $vmpath -Force | Out-Null
}

if (-not (Get-VMSwitch -Name $vswname -ErrorAction SilentlyContinue))
{
    New-VMSwitch -Name $vswname -SwitchType $vswtype -Notes $vswnatprefix | Out-Null
    Get-NetAdapter -Name "vEthernet ($vswname)" |
        New-NetIPAddress -IPAddress $vswgateway -PrefixLength $vswprefixlength | Out-Null
    if (-not (Get-NetNat -Name $natname -ErrorAction SilentlyContinue))
    {
        New-NetNat -Name $natname -InternalIPInterfaceAddressPrefix $vswnatprefix | Out-Null
    }
    Write-Host "Virtual Switch $vswname has been created with NAT"
} else
{
    Write-Host "Virtual Switch $vswname already exists, skipping creation"
}

foreach ($name in $nodes)
{
    if (Get-VM -Name $name -ErrorAction SilentlyContinue)
    {
        Write-Warning "$name already exists, skipping"
        continue
    }

    $vmroot     = Join-Path $vmpath $name
    $nodevhddir = Join-Path $vmroot 'Virtual Hard Disks'
    $vhd        = Join-Path $nodevhddir "$name.vhdx"

    if (-not (Test-Path $nodevhddir))
    {
        New-Item -ItemType Directory -Path $nodevhddir -Force | Out-Null
    }

    New-VM -Name $name `
        -Generation 2 `
        -MemoryStartupBytes 8GB `
        -SwitchName $vswname `
        -Path $vmpath `
        -NewVHDPath $vhd `
        -NewVHDSizeBytes 64GB | Out-Null

    Set-VMProcessor $name -Count 4
    Set-VMMemory $name -DynamicMemoryEnabled:$false
    Enable-VMIntegrationService -VMName $name -Name 'Guest Service Interface'
    Set-VM $name -CheckpointType Production -AutomaticCheckpointsEnabled:$false `
        -AutomaticStartAction Nothing -AutomaticStopAction ShutDown

    $dvd = Add-VMDvdDrive -VMName $name -Path $isopath -Passthru
    Set-VMFirmware -VMName $name -FirstBootDevice $dvd -EnableSecureBoot On `
        -SecureBootTemplate MicrosoftUEFICertificateAuthority

    Set-VMNetworkAdapter -VMName $name -MacAddressSpoofing On

    Write-Host "[!] $name has been created"
    Start-VM $name
    Write-Host "[!] $name has started"
}
