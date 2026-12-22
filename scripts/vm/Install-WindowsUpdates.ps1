<#
.SYNOPSIS
    Installs one round of critical updates, security updates and update rollups.
.NOTES
    Runs on a VM as SYSTEM. Called by Update-LabVMs.ps1, which reads the last line of the output.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$categoryIds = @(
    'e6cf1350-c01b-414d-a61f-263d14d133b4' # Critical updates
    '0fa1201d-4330-4fa8-8ae9-b877473b6441' # Security updates
    '28bc880e-0592-4cbf-8f95-c79b17911d5f' # Update rollups
)

$session = New-Object -ComObject Microsoft.Update.Session
$updates = New-Object -ComObject Microsoft.Update.UpdateColl
$available = $session.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Software'").Updates
foreach ($update in $available) {
    if ($update.Categories | Where-Object CategoryID -In $categoryIds) {
        if (-not $update.EulaAccepted) { $update.AcceptEula() }
        Write-Output $update.Title
        $updates.Add($update) | Out-Null
    }
}

$installed = 0
$rebootRequired = (New-Object -ComObject Microsoft.Update.SystemInfo).RebootRequired
if ($updates.Count -gt 0) {
    $downloader = $session.CreateUpdateDownloader()
    $downloader.Updates = $updates
    $downloader.Download() | Out-Null

    $installer = $session.CreateUpdateInstaller()
    $installer.Updates = $updates
    $result = $installer.Install()
    # 2 = succeeded, 3 = succeeded with errors
    $installed = @(0..($updates.Count - 1) | Where-Object { $result.GetUpdateResult($_).ResultCode -in 2, 3 }).Count
    $rebootRequired = $rebootRequired -or $result.RebootRequired
}

Write-Output "ADAZ found=$($updates.Count) installed=$installed reboot=$rebootRequired"
