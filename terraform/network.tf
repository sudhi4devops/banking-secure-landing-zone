# Hub (shared security services) and CDE spoke. All spoke egress is forced through Azure Firewall.

resource "azurerm_virtual_network" "hub" {
  name                = "vnet-${local.name}-hub"
  location            = var.location
  resource_group_name = azurerm_resource_group.network.name
  address_space       = [var.hub_cidr]
  tags                = local.tags
}

resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [cidrsubnet(var.hub_cidr, 4, 0)]
}

resource "azurerm_virtual_network" "cde" {
  name                = "vnet-${local.name}-cde"
  location            = var.location
  resource_group_name = azurerm_resource_group.network.name
  address_space       = [var.spoke_cidr]
  tags                = local.tags
}

resource "azurerm_subnet" "app" {
  name                 = "snet-app"
  resource_group_name  = azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.cde.name
  address_prefixes     = [cidrsubnet(var.spoke_cidr, 2, 0)]
}

resource "azurerm_subnet" "private_endpoints" {
  name                              = "snet-private-endpoints"
  resource_group_name               = azurerm_resource_group.network.name
  virtual_network_name              = azurerm_virtual_network.cde.name
  address_prefixes                  = [cidrsubnet(var.spoke_cidr, 2, 1)]
  private_endpoint_network_policies = "Enabled"
}

resource "azurerm_virtual_network_peering" "hub_to_cde" {
  name                      = "hub-to-cde"
  resource_group_name       = azurerm_resource_group.network.name
  virtual_network_name      = azurerm_virtual_network.hub.name
  remote_virtual_network_id = azurerm_virtual_network.cde.id
  allow_forwarded_traffic   = true
}

resource "azurerm_virtual_network_peering" "cde_to_hub" {
  name                      = "cde-to-hub"
  resource_group_name       = azurerm_resource_group.network.name
  virtual_network_name      = azurerm_virtual_network.cde.name
  remote_virtual_network_id = azurerm_virtual_network.hub.id
  allow_forwarded_traffic   = true
}

# Default-deny NSG on the application subnet: only HTTPS from inside the CDE
resource "azurerm_network_security_group" "app" {
  name                = "nsg-${local.name}-app"
  location            = var.location
  resource_group_name = azurerm_resource_group.network.name
  tags                = local.tags

  security_rule {
    name                       = "allow-https-from-cde"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.spoke_cidr
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "deny-all-inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}

# Force-tunnel all egress from the app subnet through the firewall
resource "azurerm_route_table" "cde" {
  name                          = "rt-${local.name}-cde"
  location                      = var.location
  resource_group_name           = azurerm_resource_group.network.name
  bgp_route_propagation_enabled = false
  tags                          = local.tags

  route {
    name                   = "default-via-firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.hub.ip_configuration[0].private_ip_address
  }
}

resource "azurerm_subnet_route_table_association" "app" {
  subnet_id      = azurerm_subnet.app.id
  route_table_id = azurerm_route_table.cde.id
}
