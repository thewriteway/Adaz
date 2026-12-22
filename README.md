# Adaz: Active Directory Hunting Lab in Azure

This project allows you to **easily spin up Active Directory labs in Azure** with a Windows Server 2025 domain controller, domain-joined Windows 11 workstations and Sysmon. It runs from any Windows computer with Terraform and the Azure CLI, and configures the machines with PowerShell.

```mermaid
flowchart LR
    you[Your computer] -- "RDP, SMB" --> dc & w1 & w2
    subgraph vnet [Azure virtual network]
        subgraph servers [Servers subnet]
            dc[Domain controller]
        end
        subgraph workstations [Workstations subnet]
            w1[Workstation 1]
            w2[Workstation 2]
        end
        w1 & w2 -- "Domain, DNS" --> dc
    end
```

A high-level configuration file describes your domain, so you can customize groups and workstations:

```yaml
dns_name: domtest.lab
dc_name: DC-1

orgunits:
- name: TestOU
  description: Test OU

groups:
- dn: CN=testgroup,CN=Users
  members: [userB, userC]

workstations:
- name: XT1-WKS
  local_admins: [userB]
- name: XT2-WKS
  local_admins: [userC]

enable_windows_firewall: no
```

## What is different in this fork

The goal is the same, but the lab is lighter, more recent and can be deployed from plain Windows.

| | Original | This fork |
|:--|:--|:--|
| Runs from | Linux or macOS | Windows |
| You need | Terraform, Azure CLI, Python and Ansible | Terraform and Azure CLI |
| Machines are configured by | Ansible, over WinRM | PowerShell scripts, delivered by Azure |
| Ports open to your IP address | RDP, SMB, WinRM, SSH and Kibana | RDP and SMB |
| Domain controller | Windows Server 2019 | Windows Server 2025 |
| Workstations | Windows 10 | Windows 11 |
| Log collection | Windows Event Forwarding to Elasticsearch and Kibana | None for now: each machine keeps its own logs |
| Domain accounts | In the same file as the domain | In [a separate file](./config/account_domain.yml) |
| Passwords | Written in the configuration files | Generated at random on your computer, and ignored by Git |
| Applying configuration changes | Run the Ansible playbooks | Run `terraform apply` again |

If you want central log collection with a web interface out of the box, the original is the better choice.

## Features

- Audit policies pre-configured
- Sysmon installed
- Domain easily configurable via YAML configuration files
- As many workstations as you want
- Random passwords, generated on your computer

## Use-cases

- **Detection engineering**: having access to a clean lab is a great way to understand what traces common attacks and lateral movement techniques leave behind.

- **Learning Active Directory**: test GPOs or various AD features (AppLocker, LAPS...) in a disposable lab.

## Getting started

### Prerequisites

- An Azure subscription. You can [create one for free](https://azure.microsoft.com/free/). The default lab uses 6 vCPUs (3 machines with 2 vCPUs each), so check the [quota](./doc/troubleshooting.md) of your subscription.

- [Terraform](https://developer.hashicorp.com/terraform/install) 1.9 or later, and the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli-windows):

  ```powershell
  winget install Hashicorp.Terraform
  winget install Microsoft.AzureCLI
  ```

### Usage

1. Optionally edit the files in [`config`](./config) according to your needs ([reference](./doc/configuration_reference.md)).

2. Generate the passwords of the lab accounts, from the root of the repository:

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\New-LabPasswords.ps1
   ```

   They are saved in `config\passwords.json`, which Git ignores. [More about passwords](./doc/configuration_reference.md#passwordsjson)

3. Log in to Azure. The lab is created in the subscription you select here.

   ```powershell
   az login
   ```

4. Create the lab:

   ```powershell
   cd terraform
   terraform init
   terraform apply
   ```

Once finished, Terraform displays the commands to connect to each machine with Remote Desktop. Run them from a Command Prompt or PowerShell.

By default, resources are deployed in the `UK South` region under a resource group `ad-domtest-lab`. You can change both with Terraform variables:

```powershell
terraform apply -var "region=East US 2" -var "resource_group=my-lab"
```

When you no longer need the lab, [destroy it](./doc/operations.md#destroying-the-lab) to stop paying for it.

## Documentation

- [Frequently Asked Questions](./doc/faq.md)
- [Configuration reference](./doc/configuration_reference.md)
- [Audit policies enabled](./doc/audit_policies.md)
- [Architecture](./doc/architecture.md)
- [Troubleshooting common issues](./doc/troubleshooting.md)
- [Common operations: adding users, installing updates, destroying the lab, etc.](./doc/operations.md)
- [Project structure](./doc/structure.md)
- [Terraform variables available](./terraform/vars.tf)

## Credits

Credits go to Christophe Tafani-Dereeper for the original code.
