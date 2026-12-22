# Frequently Asked Questions

- [How much does it cost?](#how-much-does-it-cost)
- [Who can access my lab?](#who-can-access-my-lab)
- [X is insecure!](#x-is-insecure)

## How much does it cost?

These estimates date from 2020, with smaller machines than the current defaults, so expect to pay more. Use the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/) for current prices.

|    Region    |  Number of workstations |  Size of DC and workstations |  Estimated price per hour (USD) |
|:------------:|:-----------------------:|:----------------------------:|:-------------------------------:|
| West Europe  |            2            |         Standard_D1_v2       |               **$0.33**          |
|   Us East 2  |            2            |         Standard_D1_v2       |               **$0.43**          |

The cost is not negligible if you leave the lab run continuously. It is mostly induced by the virtual machines (~90%) and the storage (~9%), so you can reduce it by spinning up only 1 workstation. You cannot play on the storage costs because they are enforced by the VM type and the base image.

## Who can access my lab?

By default, only your public outgoing IP (as returned by icanhazip.com) is allowed to access your lab. This is configured on the Network Security Groups attached to VM interfaces.

Make sure your IP didn't change compared to when you last ran `terraform apply`. If it did change, just run `terraform apply` and the whitelisted IP will be automatically updated for you.

## X is insecure!

Some of the components of this lab are not optimally secure: all machines have a public IP (although restricted to your outgoing IP), policies turn off most of Windows Defender, passwords are stored in plain text on your computer, in `config\passwords.json` and the Terraform state, a local administrator account with the same password is created on every workstation, etc. The lab isn't hardened because it is, well, *a lab*.
