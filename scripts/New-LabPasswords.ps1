<#
.SYNOPSIS
    Generates the passwords of the lab accounts and saves them in config\passwords.json.
.DESCRIPTION
    Runs on your computer, before Terraform. Creates a random password for every account in the
    configuration files. Passwords that already exist are kept, so run it again after adding users.
.PARAMETER Force
    Replaces all the existing passwords. If the lab is already deployed, the next "terraform apply"
    then rebuilds its machines.
.EXAMPLE
    .\scripts\New-LabPasswords.ps1
#>
[CmdletBinding()]
param(
    # The config folder of this repository by default
    [string]$ConfigDirectory,

    [switch]$Force
)

$ErrorActionPreference = 'Stop'

function Get-RandomPassword {
    # 64 characters, so that a random byte maps evenly to them. Excludes the ones that look alike
    # (0 O 1 I l) and the ones that Command Prompt or PowerShell would interpret.
    $alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789-_.+=@#'
    $random = [Security.Cryptography.RandomNumberGenerator]::Create()
    $bytes = [byte[]]::new(20)
    try {
        # Azure requires several types of characters: try again until all of them are present
        do {
            $random.GetBytes($bytes)
            $password = -join ($bytes | ForEach-Object { $alphabet[$_ % 64] })
        } until ($password -cmatch '[A-Z]' -and $password -cmatch '[a-z]' -and $password -match '[0-9]' -and $password -match '[-_.+=@#]')
    }
    finally {
        $random.Dispose()
    }
    $password
}

function Get-ConfiguredUser([string]$Path, [string]$Key) {
    # Windows PowerShell can't read YAML. This finds the users listed under a key, written as
    # "- name", "- username: name" or "[name, name]". Terraform checks that none is missing.
    $keyIndent = -1
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        $line = $line -replace '(^|\s)#.*$'
        if (-not $line.Trim()) { continue }

        if ($line -match "^(\s*(?:-\s+)?)$Key\s*:\s*(.*)$") {
            $keyIndent = $Matches[1].Length
            $names = $Matches[2].Trim(' ', '[', ']') -split '\s*,\s*'
        }
        elseif ($keyIndent -lt 0) {
            continue
        }
        else {
            $indent = $line.Length - $line.TrimStart().Length
            if ($indent -lt $keyIndent -or ($indent -eq $keyIndent -and $line -notmatch '^\s*-\s')) {
                $keyIndent = -1
                continue
            }
            $names = if ($line -match '\busername\s*:\s*([^,}]+)') { $Matches[1] }
            elseif ($line -match '^\s*-\s+([^:]+)$') { $Matches[1] }
            else { continue }
        }

        $names -replace '^.*\busername\s*:\s*' |
            ForEach-Object { $_.Trim(' ', '{', '}', '"', "'") } |
            Where-Object { $_ -and $_ -notmatch ':' }
    }
}

if (-not $ConfigDirectory) { $ConfigDirectory = Join-Path -Path $PSScriptRoot -ChildPath '..\config' }
$ConfigDirectory = (Resolve-Path -Path $ConfigDirectory).ProviderPath
$path = Join-Path -Path $ConfigDirectory -ChildPath 'passwords.json'
$domainUsers = @(Get-ConfiguredUser -Path (Join-Path $ConfigDirectory 'account_domain.yml') -Key 'domusers')
$localUsers = @(Get-ConfiguredUser -Path (Join-Path $ConfigDirectory 'domain-config.yml') -Key 'local_users')

$existing = $null
if ((Test-Path -Path $path) -and -not $Force) {
    $existing = [IO.File]::ReadAllText($path) | ConvertFrom-Json
}
$script:created = 0

function Get-PasswordSet($Current, [string[]]$Name) {
    # Keeps the current passwords, including those of users that are no longer in the configuration
    $set = [ordered]@{}
    if ($Current) {
        foreach ($property in $Current.PSObject.Properties) { $set[$property.Name] = $property.Value }
    }
    foreach ($item in $Name) {
        if (-not $set[$item]) {
            $set[$item] = Get-RandomPassword
            $script:created++
        }
    }
    $set
}

$passwords = Get-PasswordSet -Current $existing -Name 'domadmin', 'domrestore', 'local_admin'
$passwords['domusers'] = Get-PasswordSet -Current $existing.domusers -Name $domainUsers
$passwords['local_users'] = Get-PasswordSet -Current $existing.local_users -Name $localUsers

# Without a byte order mark, which Terraform doesn't accept
[IO.File]::WriteAllText($path, ($passwords | ConvertTo-Json) + [Environment]::NewLine)

Write-Output "$script:created passwords generated in $path"
if ($Force) {
    Write-Warning 'If the lab is already deployed, the next "terraform apply" rebuilds its machines.'
}
