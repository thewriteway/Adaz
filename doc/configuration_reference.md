# Configuration reference

The lab is configured by the YAML files in [`config`](../config). They contain no passwords: those are in [`passwords.json`](#passwordsjson), which you generate.

## `domain-config.yml`

```yaml
# FQDN of your domain
dns_name: hunter.lab

# Hostname of the domain controller
dc_name: DC-1

# Organizational units, created at the root of the domain
orgunits:
- name: France
  description: French users

# Domain groups to create. The dn is relative to the domain.
groups:
- dn: CN=MyRole,OU=France
  members: [john, brent]
- dn: CN=AllMyUsers,CN=Users
  members: [john, brent, dany]

workstations:
- name: XTOF-WKS # 15 characters at most
  # Local users to create on the machine
  local_users: [localuser, localuser2]

  # Local admins of the machine - can be domain or local users
  local_admins: [john, dany, localuser2]

- name: DANY-WKS

# Should the Windows firewall of the workstations be enabled?
enable_windows_firewall: no
```

## `account_domain.yml`

```yaml
# Domain users
domusers:
- username: john
- username: brent
  firstname: Brent
  OU: OU=France # relative to the domain, CN=Users by default
- username: dany

# Domain administrator
domadmin:
  username: master
```

## `account_local.yml`

The local administrator created on every workstation.

```yaml
local_admin:
  username: master
```

## `passwords.json`

The passwords of all the accounts above. This script creates the file:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\New-LabPasswords.ps1
```

```json
{
    "domadmin": "<domain administrator>",
    "domrestore": "<Directory Services Restore Mode of the domain controller>",
    "local_admin": "<local administrator of the workstations>",
    "domusers": {
        "john": "<domain user>"
    },
    "local_users": {
        "localuser": "<local user, the same on every workstation>"
    }
}
```

- Each password is random and has 20 characters.
- Git ignores the file, so it stays on your computer. The passwords are in plain text, there and in the Terraform state.
- The script keeps the passwords that already exist. Run it again after adding users: `terraform apply` stops if a password is missing.
- To choose a password yourself, for instance a weak one to practice attacks, edit the file. Users can have any password. Those of `domadmin` and `local_admin` must meet [Azure's requirements](https://learn.microsoft.com/azure/virtual-machines/windows/faq#what-are-the-password-requirements-when-creating-a-vm-).
- To replace all the passwords, add `-Force`.

Changes apply at the next `terraform apply`. **Changing `domadmin` or `local_admin` rebuilds machines**, so do it before you create the lab. Changing `domrestore` has no effect on an existing domain.

## Other files

- `sysmon.conf`: Sysmon configuration, from [SwiftOnSecurity/sysmon-config](https://github.com/SwiftOnSecurity/sysmon-config)
- `wef_subscription.xml`: events forwarded by the workstations
