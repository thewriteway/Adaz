<#
.SYNOPSIS
    Installs Windows updates on the lab VMs and restarts them when needed.
.DESCRIPTION
    Runs on your computer. Requires the Azure CLI, logged in with "az login".
.EXAMPLE
    .\scripts\Update-LabVMs.ps1
.EXAMPLE
    .\scripts\Update-LabVMs.ps1 -Kind workstation -ResourceGroup my-lab
#>
[CmdletBinding()]
param(
    [ValidateSet('all', 'domain-controller', 'workstation')]
    [string]$Kind = 'all',

    [string]$ResourceGroup = 'ad-domtest-lab',

    # Some updates only become available once others are installed
    [ValidateRange(1, 10)]
    [int]$MaxRounds = 5
)

$ErrorActionPreference = 'Stop'

function Invoke-AzureCli([string[]]$Arguments) {
    $output = az @Arguments --only-show-errors --output json
    if ($LASTEXITCODE -ne 0) { throw "az $($Arguments[0..2] -join ' ') failed." }
    if ($output) { $output | Out-String | ConvertFrom-Json }
}

$script = Join-Path -Path $PSScriptRoot -ChildPath 'vm\Install-WindowsUpdates.ps1'
$vms = @(Invoke-AzureCli 'vm', 'list', '--resource-group', $ResourceGroup) |
    ForEach-Object { $_ } |
    Where-Object { $_.tags.kind -and $Kind -in 'all', $_.tags.kind }
if (-not $vms) { throw "No matching VM found in resource group $ResourceGroup." }

foreach ($vm in $vms) {
    for ($round = 1; $round -le $MaxRounds; $round++) {
        Write-Output "$($vm.name): installing updates (round $round)..."
        $target = '--resource-group', $ResourceGroup, '--name', $vm.name
        $response = Invoke-AzureCli (@('vm', 'run-command', 'invoke') + $target + @('--command-id', 'RunPowerShellScript', '--scripts', "@$script"))
        $log = $response.value.message -join "`n"
        if ($log -notmatch 'ADAZ found=(\d+) installed=(\d+) reboot=(True|False)') {
            throw "$($vm.name): updating failed.`n$log"
        }
        $found, $installed, $reboot = [int]$Matches[1], [int]$Matches[2], ($Matches[3] -eq 'True')

        Write-Output "$($vm.name): $installed of $found updates installed."
        if ($reboot) {
            Write-Output "$($vm.name): restarting..."
            Invoke-AzureCli (@('vm', 'restart') + $target)
        }
        if ($installed -eq 0) { break }
    }
    if ($found -gt $installed) { Write-Warning "$($vm.name): $($found - $installed) updates could not be installed." }
}
