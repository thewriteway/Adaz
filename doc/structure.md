# Project structure

## `config/`

Your domain, its accounts, their passwords (once generated), and the Sysmon and event forwarding configurations. See the [configuration reference](./configuration_reference.md).

## `scripts/`

- `New-LabPasswords.ps1`: generates the passwords of the lab accounts. Runs on your computer.
- `Update-LabVMs.ps1`: installs Windows updates on the lab. Runs on your computer.
- `vm/`: scripts that run inside the machines
  - `Install-Forest.ps1`: creates the domain
  - `Set-Domain.ps1`: OUs, groups, users, password policy and Windows Defender policy
  - `Set-Baseline.ps1`: remoting, Sysmon and audit policies, on every machine
  - `Set-EventCollector.ps1`: receives the forwarded events on the domain controller. Not used for now.
  - `Set-Workstation.ps1`: local accounts, firewall and event forwarding on the workstations
  - `Install-WindowsUpdates.ps1`: used by `Update-LabVMs.ps1`

## `terraform/`

- `domain_controller.tf`: domain controller and the scripts it runs
- `workstations.tf`: workstations and the scripts they run
- `network.tf`: resource group, virtual network, subnets and network security group
- `locals.tf`: values read from `config/`
- `vars.tf`: variables you can change
- `outputs.tf`: connection details displayed at the end
- `versions.tf`: Terraform and provider versions
