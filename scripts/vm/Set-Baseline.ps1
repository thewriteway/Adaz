<#
.SYNOPSIS
    Applies the settings shared by every machine: remoting, desktop tweaks, Sysmon and audit policies.
.NOTES
    Runs on every VM as SYSTEM, through Azure Run Command. Safe to run again.
    Terraform fills in the Sysmon configuration below with config/sysmon.conf (gzip + base64).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$sysmonConfig = '__SYSMON_CONFIG__'
$sysmonExe = 'C:\sysmon.exe'
$sysmonConf = 'C:\sysmon.conf'

function Invoke-Native([string]$Command, [string[]]$Arguments) {
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Command $Arguments failed with exit code $LASTEXITCODE" }
}

#region Remoting (also required by Windows Event Forwarding)
Enable-PSRemoting -Force -SkipNetworkProfileCheck | Out-Null
Set-Service -Name WinRM -StartupType Automatic
#endregion

#region Desktop
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut('C:\Users\Public\Desktop\PowerShell.lnk')
$shortcut.TargetPath = 'powershell.exe'
$shortcut.Save()

# Hide the taskbar search box for every profile created from now on
Invoke-Native reg.exe 'load', 'HKU\AdazDefault', 'C:\Users\Default\NTUSER.DAT'
try {
    Invoke-Native reg.exe 'add', 'HKU\AdazDefault\SOFTWARE\Microsoft\Windows\CurrentVersion\Search', '/v', 'SearchboxTaskbarMode', '/t', 'REG_DWORD', '/d', '0', '/f'
}
finally {
    Invoke-Native reg.exe 'unload', 'HKU\AdazDefault'
}
#endregion

#region Sysmon
$compressed = [IO.MemoryStream]::new([Convert]::FromBase64String($sysmonConfig))
$gzip = [IO.Compression.GZipStream]::new($compressed, [IO.Compression.CompressionMode]::Decompress)
$xml = [IO.MemoryStream]::new()
$gzip.CopyTo($xml)
Set-Content -Path $sysmonConf -Value $xml.ToArray() -Encoding Byte

# Checks the file too, because recent versions of Windows include their own Sysmon, turned off by default
if ((Test-Path -Path $sysmonExe) -and (Get-Service -Name sysmon -ErrorAction SilentlyContinue)) {
    Invoke-Native $sysmonExe '-c', $sysmonConf
}
else {
    Invoke-WebRequest -Uri 'https://live.sysinternals.com/Sysmon64.exe' -OutFile $sysmonExe -UseBasicParsing
    if ((Get-AuthenticodeSignature -FilePath $sysmonExe).Status -ne 'Valid') {
        throw 'The downloaded Sysmon executable does not have a valid signature.'
    }
    Invoke-Native $sysmonExe '-accepteula', '-i', $sysmonConf
}
#endregion

#region Audit policies and event log permissions
$auditKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit'
if (-not (Test-Path -Path $auditKey)) { New-Item -Path $auditKey -Force | Out-Null }
Set-ItemProperty -Path $auditKey -Name ProcessCreationIncludeCmdLine_Enabled -Value 1 -Type DWord

$categories = 'Account Logon', 'Account Management', 'Detailed Tracking', 'DS Access', 'Logon/Logoff', 'Policy Change', 'Privilege Use', 'System'
foreach ($category in $categories) {
    Invoke-Native auditpol.exe '/set', "/category:$category", '/success:enable', '/failure:enable'
}

# Event forwarding reads the logs as Network Service.
# net.exe rather than Add-LocalGroupMember, which is unreliable on domain controllers.
if (-not ((net.exe localgroup 'Event Log Readers') -match 'NETWORK SERVICE')) {
    Invoke-Native net.exe 'localgroup', 'Event Log Readers', 'NT AUTHORITY\NETWORK SERVICE', '/add'
}
$logAccess = 'O:BAG:SYD:(A;;0xf0005;;;SY)(A;;0x5;;;BA)(A;;0x1;;;S-1-5-32-573)(A;;0x1;;;NS)'
foreach ($log in 'Security', 'Microsoft-Windows-Sysmon/Operational') {
    Invoke-Native wevtutil.exe 'set-log', $log, "/ca:$logAccess"
}
#endregion

Write-Output 'Baseline applied.'
