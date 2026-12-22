output "dc_public_ip" {
  description = "Public IP address of the domain controller"
  value       = azurerm_public_ip.main.ip_address
}

output "workstations_public_ips" {
  description = "Public IP address of each workstation"
  value       = { for name, ip in azurerm_public_ip.workstation : name => ip.ip_address }
}

output "what_next" {
  description = "How to connect to the lab"
  value       = <<-EOF

    ####################
    ###  WHAT NEXT?  ###
    ####################

    RDP to your domain controller:
    cmdkey /generic:"TERMSRV/${azurerm_public_ip.main.ip_address}" /user:"${local.domain.dns_name}\${local.accounts.domadmin.username}" /pass:"${local.accounts.domadmin.password}"
    mstsc /v:${azurerm_public_ip.main.ip_address}
    cmdkey /delete:TERMSRV/${azurerm_public_ip.main.ip_address}
    %{~for name, ip in azurerm_public_ip.workstation}
    RDP to ${name}:
    cmdkey /generic:"TERMSRV/${ip.ip_address}" /user:"${local.local_admin.username}" /pass:"${local.local_admin.password}"
    mstsc /v:${ip.ip_address}
    cmdkey /delete:TERMSRV/${ip.ip_address}
    %{~endfor}
  EOF
}
