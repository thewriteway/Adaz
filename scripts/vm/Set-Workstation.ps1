<#
.SYNOPSIS
    Applies the per-workstation configuration: local accounts, firewall and event forwarding.
.NOTES
    Runs on domain-joined workstations as SYSTEM, through Azure Run Command. Safe to run again.
#>
[CmdletBinding()]
param(
    # Base64-encoded JSON: { dns_name, dc_name, domain_users, local_users, local_admins, enable_windows_firewall }
    [Parameter(Mandatory)]
    [string]$Config
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$settings = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Config)) | ConvertFrom-Json

function Add-GroupMember([string]$Group, [string]$Member) {
    try {
        Add-LocalGroupMember -Group $Group -Member $Member
    }
    catch [Microsoft.PowerShell.Commands.MemberExistsException] {
        Write-Verbose "$Member is already in $Group"
    }
}

function Write-RegistryValue([string]$Path, [string]$Name, $Value, [string]$Type) {
    if (-not (Test-Path -Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type
}

# The secure channel can take a moment after the reboot that follows the domain join
function Test-DomainTrust {
    try { Test-ComputerSecureChannel } catch { $false }
}
$deadline = (Get-Date).AddMinutes(10)
while (-not (Test-DomainTrust)) {
    if ((Get-Date) -gt $deadline) { throw "No trusted connection to the domain $($settings.dns_name)." }
    Start-Sleep -Seconds 10
}

foreach ($user in $settings.domain_users) {
    Add-GroupMember -Group 'Remote Desktop Users' -Member "$($settings.dns_name)\$user"
}

foreach ($user in $settings.local_users) {
    # Either "name" or { username, password }. The password defaults to the username.
    $name = if ($user.username) { $user.username } else { $user }
    $password = if ($user.password) { $user.password } else { $name }
    $securePassword = ConvertTo-SecureString -String $password -AsPlainText -Force
    if (Get-LocalUser -Name $name -ErrorAction SilentlyContinue) {
        Set-LocalUser -Name $name -Password $securePassword
    }
    else {
        New-LocalUser -Name $name -Password $securePassword | Out-Null
    }
}

foreach ($admin in $settings.local_admins) {
    $isLocal = Get-LocalUser -Name $admin -ErrorAction SilentlyContinue
    $member = if ($isLocal) { $admin } else { "$($settings.dns_name)\$admin" }
    Add-GroupMember -Group 'Administrators' -Member $member
}

$firewall = if ($settings.enable_windows_firewall) { 'True' } else { 'False' }
Set-NetFirewallProfile -All -Enabled $firewall

# Skip the "Choose your privacy settings" screen at first logon
Write-RegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OOBE' -Name DisablePrivacyExperience -Value 1 -Type DWord

# Forward events to the domain controller
$collector = "Server=http://$($settings.dc_name).$($settings.dns_name):5985/wsman/SubscriptionManager/WEC,Refresh=10"
Write-RegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\EventLog\EventForwarding\SubscriptionManager' -Name '1' -Value $collector -Type String
gpupdate.exe /force
Restart-Service -Name WinRM

Write-Output 'Workstation configured.'
