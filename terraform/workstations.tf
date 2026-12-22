resource "azurerm_public_ip" "workstation" {
  for_each = local.workstations

  name                    = "${var.prefix}-${each.key}-ingress"
  location                = azurerm_resource_group.main.location
  resource_group_name     = azurerm_resource_group.main.name
  allocation_method       = "Static"
  idle_timeout_in_minutes = 30
}

resource "azurerm_network_interface" "workstation" {
  for_each = local.workstations

  name                = "${var.prefix}-${each.key}-nic"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_servers         = [local.dc_private_ip]

  ip_configuration {
    name                          = "static"
    subnet_id                     = azurerm_subnet.workstations.id
    private_ip_address_allocation = "Static"
    private_ip_address            = cidrhost(var.workstations_subnet_cidr, 10 + each.value.index)
    public_ip_address_id          = azurerm_public_ip.workstation[each.key].id
  }
}

resource "azurerm_network_interface_security_group_association" "workstation" {
  for_each = local.workstations

  network_interface_id      = azurerm_network_interface.workstation[each.key].id
  network_security_group_id = azurerm_network_security_group.windows.id
}

resource "azurerm_windows_virtual_machine" "workstation" {
  for_each = local.workstations

  name                  = each.key
  computer_name         = each.key
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  size                  = var.workstations_vm_size
  network_interface_ids = [azurerm_network_interface.workstation[each.key].id]
  timezone              = "Central European Standard Time"

  admin_username = local.local_admin.username
  admin_password = local.passwords.local_admin

  # Trusted Launch, required by Windows 11
  secure_boot_enabled = true
  vtpm_enabled        = true

  # To list the available images: az vm image list-skus --publisher MicrosoftWindowsDesktop --offer windows-11 --location uksouth --output table
  source_image_reference {
    publisher = "MicrosoftWindowsDesktop"
    offer     = "windows-11"
    sku       = "win11-26h2-pro"
    version   = "latest"
  }

  os_disk {
    name                 = "${each.key}-os-disk"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }

  boot_diagnostics {}

  tags = {
    kind = "workstation"
  }

  # Workstations resolve names through the domain controller, so it has to be up first
  depends_on = [azurerm_virtual_machine_run_command.dc_domain]
}

# Joins the domain, then reboots
resource "azurerm_virtual_machine_extension" "domain_join" {
  for_each = local.workstations

  name                       = "domain-join"
  virtual_machine_id         = azurerm_windows_virtual_machine.workstation[each.key].id
  publisher                  = "Microsoft.Compute"
  type                       = "JsonADDomainExtension"
  type_handler_version       = "1.3"
  auto_upgrade_minor_version = true

  settings = jsonencode({
    Name    = local.domain.dns_name
    User    = "${local.domain.dns_name}\\${local.accounts.domadmin.username}"
    Restart = "true"
    Options = "3" # Join the domain and create the computer account
  })

  protected_settings = jsonencode({
    Password = local.passwords.domadmin
  })
}

# Makes sure that the reboot is over before the scripts start
resource "time_sleep" "workstation_reboot" {
  for_each = local.workstations

  create_duration = "1m"

  triggers = {
    vm_id = azurerm_windows_virtual_machine.workstation[each.key].virtual_machine_id
  }

  depends_on = [azurerm_virtual_machine_extension.domain_join]
}

resource "azurerm_virtual_machine_run_command" "workstation" {
  for_each = local.workstations

  name               = "set-workstation"
  location           = azurerm_resource_group.main.location
  virtual_machine_id = azurerm_windows_virtual_machine.workstation[each.key].id

  source {
    script = local.workstation_script
  }

  protected_parameter {
    name = "Config"
    value = base64encode(jsonencode({
      dns_name     = local.domain.dns_name
      dc_name      = local.domain.dc_name
      domain_users = local.accounts.domusers[*].username
      local_users = [
        for user in try(each.value.local_users, []) : {
          username = try(user.username, user)
          password = local.passwords.local_users[try(user.username, user)]
        }
      ]
      local_admins            = try(each.value.local_admins, [])
      enable_windows_firewall = try(local.domain.enable_windows_firewall, false)
    }))
  }

  depends_on = [time_sleep.workstation_reboot]
}
