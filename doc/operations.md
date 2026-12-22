# Common operations

Run these commands in PowerShell, from the root of the repository.

## Viewing how to connect to your machines

```powershell
terraform -chdir=terraform output
```

## Finding the passwords

They are in `config\passwords.json`. See the [configuration reference](./configuration_reference.md#passwordsjson) to change them.

## Adding users, groups, OUs or workstations

Change the files in [`config`](../config), then run the following. The first command generates the passwords of new users, and keeps the existing ones.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\New-LabPasswords.ps1
terraform -chdir=terraform apply
```

If you first created the lab with non-default variables (e.g. the Azure region), include them again.

Items that you remove from the configuration are not deleted from the domain, except workstations. Changing the name of the domain, or the name or password of an administrator account, rebuilds machines.

## Applying OS updates

The latest updates are not installed when the lab is created. To install critical updates, security updates and update rollups:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\Update-LabVMs.ps1
```

Machines restart when needed. Use `-Kind domain-controller` or `-Kind workstation` to update only some of them, and `-ResourceGroup` if you changed the name of the resource group.

## Destroying the lab

```powershell
terraform -chdir=terraform destroy
```

If that fails, delete the resource group and the Terraform state. **This deletes everything in the resource group.**

```powershell
az group delete --name ad-domtest-lab
Remove-Item terraform\terraform.tfstate
```
