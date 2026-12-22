<#
.SYNOPSIS
    Makes this server collect the events forwarded by the workstations (Windows Event Forwarding).
.NOTES
    Runs on the domain controller as SYSTEM, through Azure Run Command. Safe to run again.
    Terraform replaces the __WEF_SUBSCRIPTION__ placeholder with config/wef_subscription.xml (base64).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$subscriptionFile = 'C:\subscription.xml'
[xml]$subscription = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('__WEF_SUBSCRIPTION__'))

function Invoke-Native([string]$Command, [string[]]$Arguments) {
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Command $Arguments failed with exit code $LASTEXITCODE" }
}

Set-Service -Name Wecsvc -StartupType Automatic
Start-Service -Name Wecsvc
Invoke-Native wevtutil.exe 'set-log', 'ForwardedEvents', '/enabled:true'

# The built-in WinRM rule may not cover the workstations, which are in another subnet
$ruleName = 'Adaz-EventForwarding'
if (-not (Get-NetFirewallRule -Name $ruleName -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name $ruleName -DisplayName 'Windows Event Forwarding' -Direction Inbound -Protocol TCP -LocalPort 5985 -Action Allow | Out-Null
}

# WinRM and the event collector must share the URL when they run in separate processes.
# https://support.microsoft.com/en-us/help/4494462/events-not-forwarded-if-the-collector-runs-windows-server
$url = 'http://+:5985/wsman/'
$reservation = (netsh.exe http show urlacl "url=$url") -join "`n"
if ($reservation -notmatch 'Wecsvc') {
    if ($reservation -match [regex]::Escape($url)) {
        Invoke-Native netsh.exe 'http', 'delete', 'urlacl', "url=$url"
    }
    $sddl = 'D:(A;;GX;;;S-1-5-80-569256582-2953403351-2909559716-1301513147-412116970)(A;;GX;;;S-1-5-80-4059739203-877974739-1245631912-527174227-2996563517)'
    Invoke-Native netsh.exe 'http', 'add', 'urlacl', "url=$url", "sddl=$sddl"
    Restart-Service -Name Wecsvc
}

$action = 'create-subscription', $subscriptionFile
if ((wecutil.exe enum-subscription) -contains $subscription.Subscription.SubscriptionId) {
    # The type can only be set at creation
    $type = $subscription.Subscription['SubscriptionType']
    $subscription.Subscription.RemoveChild($type) | Out-Null
    $action = 'set-subscription', "/c:$subscriptionFile"
}
$subscription.Save($subscriptionFile)
Invoke-Native wecutil.exe $action

Write-Output 'Event collector configured.'
