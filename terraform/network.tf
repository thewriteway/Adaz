resource "azurerm_resource_group" "main" {
  name     = var.resource_group
  location = var.region
}

resource "azurerm_virtual_network" "main" {
  name                = "${var.prefix}-network"
  address_space       = ["10.0.4.0/22"]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_subnet" "servers" {
  name                 = "servers"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.servers_subnet_cidr]
}

resource "azurerm_subnet" "workstations" {
  name                 = "workstations"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.workstations_subnet_cidr]
}

# Applied to every VM: only your own public IP address gets in
resource "azurerm_network_security_group" "windows" {
  name                = "windows-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  dynamic "security_rule" {
    for_each = {
      Allow-RDP = { priority = 100, port = "3389" }
      # Still blocked by the Windows Firewall if enabled
      Allow-SMB = { priority = 103, port = "445" }
    }

    content {
      name                       = security_rule.key
      priority                   = security_rule.value.priority
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = security_rule.value.port
      source_address_prefix      = "${local.public_ip}/32"
      destination_address_prefix = "*"
    }
  }
}
