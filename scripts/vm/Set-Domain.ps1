<#
.SYNOPSIS
    Creates the OUs, groups and users of the lab domain, and applies its policies.
.NOTES
    Runs on the domain controller as SYSTEM, through Azure Run Command.
    Safe to run again: existing objects are updated to match the configuration.
#>
[CmdletBinding()]
param(
    # Base64-encoded JSON: { dns_name, admin, orgunits, groups, users }
    [Parameter(Mandatory)]
    [string]$Config
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$settings = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Config)) | ConvertFrom-Json

function Wait-Domain {
    # Active Directory takes a few minutes to start after the promotion reboot
    $deadline = (Get-Date).AddMinutes(20)
    while ($true) {
        try {
            $domain = Get-ADDomain -Identity $settings.dns_name
            Get-GPO -Name 'Default Domain Policy' | Out-Null
            return $domain
        }
        catch {
            if ((Get-Date) -gt $deadline) { throw }
            Start-Sleep -Seconds 15
        }
    }
}

function Test-DirectoryObject([string]$DistinguishedName) {
    try {
        Get-ADObject -Identity $DistinguishedName | Out-Null
        return $true
    }
    catch [Microsoft.ActiveDirectory.Management.ADIdentityNotFoundException] {
        return $false
    }
}

$domainDn = (Wait-Domain).DistinguishedName

# Must come first: user passwords may be as weak as the username
Set-ADDefaultDomainPasswordPolicy -Identity $settings.dns_name -MinPasswordLength 1 -ComplexityEnabled $false

# The administrator was created before the domain existed, so it may lack the AES keys that
# Windows Server 2025 requires for Kerberos. Setting its password again creates them.
$adminPassword = ConvertTo-SecureString -String $settings.admin.password -AsPlainText -Force
Set-ADAccountPassword -Identity $settings.admin.username -Reset -NewPassword $adminPassword

# The workstations use this server as their DNS server: send what it doesn't know to Azure
Set-DnsServerForwarder -IPAddress 168.63.129.16

foreach ($ou in $settings.orgunits) {
    if (-not (Test-DirectoryObject "OU=$($ou.name),$domainDn")) {
        $description = if ($ou.description) { $ou.description } else { $ou.name }
        New-ADOrganizationalUnit -Name $ou.name -Path $domainDn -Description $description -ProtectedFromAccidentalDeletion $false
    }
}

foreach ($user in $settings.users) {
    $password = if ($user.password) { $user.password } else { $user.username }
    $securePassword = ConvertTo-SecureString -String $password -AsPlainText -Force
    $container = if ($user.OU) { $user.OU } else { 'CN=Users' }
    $path = "$container,$domainDn"
    $attributes = @{
        GivenName         = if ($user.firstname) { $user.firstname } else { $user.username }
        UserPrincipalName = "$($user.username)@$($settings.dns_name)"
        Description       = 'Created by Adaz'
        Enabled           = $true
    }

    $existing = Get-ADUser -Filter "SamAccountName -eq '$($user.username)'"
    if ($existing) {
        Set-ADAccountPassword -Identity $existing -Reset -NewPassword $securePassword
        Set-ADUser -Identity $existing @attributes
        if ($existing.DistinguishedName -ne "CN=$($user.username),$path") {
            Move-ADObject -Identity $existing -TargetPath $path
        }
    }
    else {
        New-ADUser -Name $user.username -SamAccountName $user.username -AccountPassword $securePassword -Path $path @attributes
    }
}

foreach ($group in $settings.groups) {
    # "CN=Hunters,CN=Users" => name "Hunters", created in "CN=Users"
    $rdn, $parent = $group.dn -split ',', 2
    $groupDn = "$($group.dn),$domainDn"
    if (-not (Test-DirectoryObject $groupDn)) {
        New-ADGroup -Name ($rdn -replace '^CN=') -Path "$parent,$domainDn" -GroupScope Global
    }
    if ($group.members) {
        Add-ADGroupMember -Identity $groupDn -Members $group.members
    }
}

# Turn off Windows Defender on every domain-joined machine (ignored where tamper protection is on)
$defenderKey = 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender'
$defenderPolicies = [ordered]@{
    $defenderKey                         = 'DisableAntiSpyware', 'DisableAntiVirus', 'DisableRoutinelyTakingAction'
    "$defenderKey\Real-Time Protection"  = 'DisableRealtimeMonitoring', 'DisableBehaviorMonitoring', 'DisableOnAccessProtection', 'DisableScanOnRealtimeEnable'
}
foreach ($key in $defenderPolicies.Keys) {
    foreach ($name in $defenderPolicies[$key]) {
        Set-GPRegistryValue -Name 'Default Domain Policy' -Key $key -ValueName $name -Type DWord -Value 1 | Out-Null
    }
}

Write-Output "Domain $($settings.dns_name) configured."
