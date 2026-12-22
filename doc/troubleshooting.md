# Troubleshooting

## RDP is unreachable

By default, only your public outgoing IP (as returned by icanhazip.com) is allowed to access your lab. This is configured on the Network Security Groups attached to VM network interfaces.

Make sure your IP didn't change compared to when you last ran `terraform apply`. If it did change, just run `terraform apply` and the whitelisted IP will be automatically updated for you.

## A script fails during `terraform apply`

The error contains the end of the script's output. To read the full output, open the machine in the [Azure portal](https://portal.azure.com) or run, for instance:

```powershell
az vm run-command show --resource-group ad-domtest-lab --vm-name domain-controller --name set-domain --instance-view
```

Then run `terraform apply` again: it resumes with the script that failed.

### "The handle is invalid", or the resource already exists

"The handle is invalid" means that the Azure agent of the machine crashed before the script started. Terraform may then lose track of the script and say that it already exists.

Delete the script from Azure, then run `terraform apply` again. For instance, for the domain controller:

```powershell
az vm run-command delete --resource-group ad-domtest-lab --vm-name domain-controller --name set-domain --yes
```

For a workstation, use its name and `set-workstation`.

## Windows Defender is still active

The lab turns Windows Defender off with a Group Policy, which Windows ignores while [tamper protection](https://learn.microsoft.com/defender-endpoint/prevent-changes-to-security-settings-with-tamper-protection) is on. If you need Defender off, turn tamper protection off in *Windows Security > Virus & threat protection > Manage settings* on that machine, then restart it.

## "Operation could not be completed as it results in exceeding approved Total Regional Cores quota"

You might run into this error when running `terraform apply`. The full error looks like this:

```
Error: compute.VirtualMachinesClient#CreateOrUpdate: Failure sending request: StatusCode=0 -- Original Error: autorest/azure: Service returned an error. Status=<nil> Code="OperationNotAllowed" Message="Ope
ration could not be completed as it results in exceeding approved Total Regional Cores quota. Additional details - Deployment Model: Resource Manager, Location: westeurope, Current Limit: 4, Current Usage:
4, Additional Required: 1, (Minimum) New Limit Required: 5. Submit a request for Quota increase at https://aka.ms/ProdportalCRP/?#create/Microsoft.Support/Parameters/%7B%22subId%22:%221c7e10d2-091b-4384-8
c75-b6d50232464a%22,%22pesId%22:%2206bfd9d3-516b-d5c6-5802-169c800dec89%22,%22supportTopicId%22:%22e12e3d1d-7fa0-af33-c6d0-3c50df9658a3%22%7D by specifying parameters listed in the ‘Details’ section for de
ployment to succeed. Please read more about quota limits at https://docs.microsoft.com/en-us/azure/azure-supportability/regional-quota-requests." 
```

If you are using a Free Trial subscription, you will need to upgrade it to a Pay As You Go subscription or to reduce the number of cores of the lab you spin up. Azure currently allows at most 5 vCPUs per region with Free Trial subscriptions

If not, follow the link included in the error message to request a quota increase (Free Trial subscriptions are not eligible for this).
