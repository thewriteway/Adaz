data "http" "public_ip" {
  url = "https://ipv4.icanhazip.com"
}

locals {
  domain      = yamldecode(file(var.domain_config_file))
  accounts    = yamldecode(file(var.domain_accounts_config_file))
  local_admin = yamldecode(file(var.accounts_config_file)).local_admin
  passwords   = jsondecode(file(var.passwords_file))

  # Names of the local users of all workstations, written as "name" or { username = "name" }
  local_users = distinct(flatten([
    for w in local.domain.workstations : [for user in try(w.local_users, []) : try(user.username, user)]
  ]))

  public_ip     = chomp(data.http.public_ip.response_body)
  dc_private_ip = cidrhost(var.servers_subnet_cidr, 10)

  # Workstations by name. The index sets the private IP address.
  workstations = { for i, w in local.domain.workstations : w.name => merge(w, { index = i }) }

  # Scripts that run inside the VMs
  scripts_dir = "${path.module}/../scripts/vm"
  baseline_script = replace(
    file("${local.scripts_dir}/Set-Baseline.ps1"),
    "__SYSMON_CONFIG__",
    base64gzip(file("${path.module}/../config/sysmon.conf"))
  )

  # Creates the forest. The script is embedded in the command, which must stay under 8191 characters.
  forest_command = format(
    "powershell.exe -NoProfile -ExecutionPolicy Bypass -Command \"& ([scriptblock]::Create([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('%s')))) -Config '%s'\"",
    filebase64("${local.scripts_dir}/Install-Forest.ps1"),
    base64encode(jsonencode({
      dns_name           = local.domain.dns_name
      safe_mode_password = local.passwords.domrestore
    }))
  )

  # Each script runs in its own block, and the first one that fails stops the others
  dc_script = <<-EOT
    param([Parameter(Mandatory)][string]$Config)
    $ErrorActionPreference = 'Stop'
    & {
    ${file("${local.scripts_dir}/Set-Domain.ps1")}
    } -Config $Config
    & {
    ${local.baseline_script}
    }
  EOT

  workstation_script = <<-EOT
    param([Parameter(Mandatory)][string]$Config)
    $ErrorActionPreference = 'Stop'
    & {
    ${local.baseline_script}
    }
    & {
    ${file("${local.scripts_dir}/Set-Workstation.ps1")}
    } -Config $Config
  EOT
}
