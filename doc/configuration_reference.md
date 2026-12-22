# Configuration reference

The lab is configured by the YAML files in [`config`](../config).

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
  # Local users to create on the machine - by default, password := username
  local_users:
  - localuser
  - username: localuser2
    password: woot

  # Local admins of the machine - can be domain or local users
  local_admins: [john, dany, localuser2]

- name: DANY-WKS

# Should the Windows firewall of the workstations be enabled?
enable_windows_firewall: no
```

## `account_domain.yml`

```yaml
# Domain users - by default, password := username
domusers:
- username: john
- username: brent
  firstname: Brent
  OU: OU=France # relative to the domain, CN=Users by default
- username: dany
  password: Dany123

# Domain administrator
domadmin:
  username: master
  password: MyP4ssword!

# Directory Services Restore Mode password of the domain controller
domrestore:
  password: MyRestoreP4ssword!
```

## `account_ansible.yml`

The local administrator created on every workstation. The file and its `ansible` key keep the name they had when the lab was configured with Ansible.

```yaml
ansible:
  username: master
  password: MyP4ssword!
```

The passwords of `domadmin` and `ansible` must meet [Azure's requirements](https://learn.microsoft.com/azure/virtual-machines/windows/faq#what-are-the-password-requirements-when-creating-a-vm-). Use passwords that you use nowhere else.

## Other files

- `sysmon.conf`: Sysmon configuration, from [SwiftOnSecurity/sysmon-config](https://github.com/SwiftOnSecurity/sysmon-config)
- `wef_subscription.xml`: events forwarded by the workstations
