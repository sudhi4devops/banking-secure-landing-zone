# Azure Firewall Premium: IDPS in deny mode, threat-intel deny, FQDN allow-list egress only.

resource "azurerm_public_ip" "firewall" {
  name                = "pip-${local.name}-fw"
  location            = var.location
  resource_group_name = azurerm_resource_group.network.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.tags
}

resource "azurerm_firewall_policy" "hub" {
  name                     = "afwp-${local.name}"
  location                 = var.location
  resource_group_name      = azurerm_resource_group.network.name
  sku                      = "Premium"
  threat_intelligence_mode = "Deny"
  tags                     = local.tags

  intrusion_detection {
    mode = "Deny"
  }
}

resource "azurerm_firewall_policy_rule_collection_group" "cde_egress" {
  name               = "cde-egress"
  firewall_policy_id = azurerm_firewall_policy.hub.id
  priority           = 200

  application_rule_collection {
    name     = "allow-approved-fqdns"
    priority = 100
    action   = "Allow"

    rule {
      name              = "approved-destinations"
      source_addresses  = [var.spoke_cidr]
      destination_fqdns = var.allowed_egress_fqdns

      protocols {
        type = "Https"
        port = 443
      }
    }
  }
}

resource "azurerm_firewall" "hub" {
  name                = "afw-${local.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.network.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Premium"
  firewall_policy_id  = azurerm_firewall_policy.hub.id
  zones               = ["1", "2", "3"]
  tags                = local.tags

  ip_configuration {
    name                 = "ipconfig"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }
}
