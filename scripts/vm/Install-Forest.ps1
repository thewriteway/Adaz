<#
.SYNOPSIS
    Creates the Active Directory forest and promotes this server to its first domain controller.
.NOTES
    Runs on the domain controller as SYSTEM, through Azure Run Command.
    The reboot is delayed so that Azure can record the result first. Terraform waits for it.
#>
[CmdletBinding()]
param(
    # Base64-encoded JSON: { dns_name, safe_mode_password }
    [Parameter(Mandatory)]
    [string]$Config
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$settings = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Config)) | ConvertFrom-Json

# 4 = backup domain controller, 5 = primary domain controller
if ((Get-CimInstance -ClassName Win32_ComputerSystem).DomainRole -ge 4) {
    Write-Output 'Already a domain controller, nothing to do.'
    return
}

Install-WindowsFeature -Name AD-Domain-Services, GPMC, RSAT-AD-AdminCenter, RSAT-ADDS-Tools, RSAT-DNS-Server | Out-Null

$forest = @{
    DomainName                    = $settings.dns_name
    SafeModeAdministratorPassword = ConvertTo-SecureString -String $settings.safe_mode_password -AsPlainText -Force
    DomainMode                    = 'Win2025'
    ForestMode                    = 'Win2025'
    InstallDns                    = $true
    NoRebootOnCompletion          = $true
    Force                         = $true
}
$result = Install-ADDSForest @forest
if ($result.Status -ne 'Success') {
    throw "Forest creation failed: $($result.Message)"
}

shutdown.exe /r /t 30 /c 'Completing domain controller promotion'
Write-Output "Forest $($settings.dns_name) created, rebooting."
