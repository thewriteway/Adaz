resource "azurerm_public_ip" "main" {
  name                    = "${var.prefix}-ingress"
  location                = azurerm_resource_group.main.location
  resource_group_name     = azurerm_resource_group.main.name
  allocation_method       = "Static"
  idle_timeout_in_minutes = 30
}

resource "azurerm_network_interface" "main" {
  name                = "${var.prefix}-nic"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  ip_configuration {
    name                          = "static"
    subnet_id                     = azurerm_subnet.servers.id
    private_ip_address_allocation = "Static"
    private_ip_address            = local.dc_private_ip
    public_ip_address_id          = azurerm_public_ip.main.id
  }
}

resource "azurerm_network_interface_security_group_association" "dc" {
  network_interface_id      = azurerm_network_interface.main.id
  network_security_group_id = azurerm_network_security_group.windows.id
}

resource "azurerm_windows_virtual_machine" "dc" {
  name                  = "domain-controller"
  computer_name         = local.domain.dc_name
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  size                  = var.dc_vm_size
  network_interface_ids = [azurerm_network_interface.main.id]
  license_type          = "Windows_Server"
  timezone              = "Central European Standard Time"

  # Becomes the domain administrator when the server is promoted
  admin_username = local.accounts.domadmin.username
  admin_password = local.passwords.domadmin

  automatic_updates_enabled = false
  patch_mode                = "Manual"

  # Trusted Launch
  secure_boot_enabled = true
  vtpm_enabled        = true

  # To list the available images: az vm image list-skus --publisher MicrosoftWindowsServer --offer WindowsServer --location uksouth --output table
  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2025-datacenter-g2"
    version   = "latest"
  }

  os_disk {
    name                 = "os-disk"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }

  boot_diagnostics {}

  tags = {
    kind = "domain-controller"
  }
}

# A script that fails also fails "terraform apply", and one that changes (or whose configuration
# changes) runs again at the next "terraform apply".
#
# Keep a single azurerm_virtual_machine_run_command per machine. The Azure agent can crash with
# "The handle is invalid" when it handles several of them at once. This is why the forest is
# created by another extension.

resource "azurerm_virtual_machine_extension" "dc_forest" {
  name                       = "create-forest"
  virtual_machine_id         = azurerm_windows_virtual_machine.dc.id
  publisher                  = "Microsoft.Compute"
  type                       = "CustomScriptExtension"
  type_handler_version       = "1.10"
  auto_upgrade_minor_version = true

  protected_settings = jsonencode({
    commandToExecute = local.forest_command
  })
}

# Install-Forest.ps1 reboots the server 30 seconds after it finishes
resource "time_sleep" "dc_reboot" {
  create_duration = "2m"

  triggers = {
    vm_id = azurerm_windows_virtual_machine.dc.virtual_machine_id
  }

  depends_on = [azurerm_virtual_machine_extension.dc_forest]
}

resource "azurerm_virtual_machine_run_command" "dc_domain" {
  name               = "set-domain"
  location           = azurerm_resource_group.main.location
  virtual_machine_id = azurerm_windows_virtual_machine.dc.id

  source {
    script = local.dc_script
  }

  protected_parameter {
    name = "Config"
    value = base64encode(jsonencode({
      dns_name = local.domain.dns_name
      admin    = merge(local.accounts.domadmin, { password = local.passwords.domadmin })
      orgunits = try(local.domain.orgunits, [])
      groups   = try(local.domain.groups, [])
      users    = [for user in local.accounts.domusers : merge(user, { password = local.passwords.domusers[user.username] })]
    }))
  }

  depends_on = [time_sleep.dc_reboot]
}
