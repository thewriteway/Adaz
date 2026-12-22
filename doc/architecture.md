# Architecture

## Network

There is one subnet for servers and one for workstations, with no filtering between the two. Every machine has a public IP address, which only accepts RDP and SMB connections from your own public IP address.

## Machines

| | Domain controller | Workstations |
|:--|:--|:--|
| Image | Windows Server 2025 Datacenter | Windows 11 Pro, version 26H2 |
| Default size | `Standard_D2s_v5` | `Standard_D2s_v5` |

The domain uses the Windows Server 2025 functional level, so older versions of Windows Server cannot be added as domain controllers. Windows 11 [doesn't support every VM size](https://learn.microsoft.com/troubleshoot/azure/virtual-machines/windows/windows-11-support-azure-virtual-machines): check the list before changing `workstations_vm_size`.

## Provisioning

Terraform creates the machines, then runs the PowerShell scripts of [`scripts/vm`](../scripts/vm) inside them with [Azure Run Command](https://learn.microsoft.com/azure/virtual-machines/windows/run-command-managed). Azure delivers the scripts through its VM agent, so no remote management port is open to the Internet.

| Step | Machine | What runs |
|:-----|:--------|:----------|
| 1 | Domain controller | `Install-Forest.ps1`, then a reboot |
| 2 | Domain controller | `Set-Domain.ps1`, then `Set-Baseline.ps1` |
| 3 | Workstations | Creation, domain join and a reboot |
| 4 | Workstations | `Set-Baseline.ps1`, then `Set-Workstation.ps1` |

The workstations wait for step 2 because they use the domain controller as their DNS server.

Each machine has a single Run Command, which contains all of its scripts, because the Azure agent can crash when it handles several of them at once. Steps 1 and 3 use other Azure extensions: `CustomScriptExtension` and `JsonADDomainExtension`.

The workstations are set up to forward their events to the domain controller, but the domain controller doesn't collect them for now: `Set-EventCollector.ps1` is not used.

If a script fails, `terraform apply` fails too, and the next `terraform apply` runs the scripts of that machine again. The same happens when you change a script or the configuration it uses. All scripts can safely run several times.
