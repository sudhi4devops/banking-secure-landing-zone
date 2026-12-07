data "azurerm_client_config" "current" {}

locals {
  name = "${var.prefix}-${var.environment}"
  tags = {
    environment         = var.environment
    owner               = "platform-security"
    cost_center         = "it-banking"
    data_classification = "restricted"
    compliance_scope    = "pci-dss-cde"
    managed_by          = "terraform"
  }
}

resource "azurerm_resource_group" "network" {
  name     = "rg-${local.name}-network"
  location = var.location
  tags     = local.tags
}

resource "azurerm_resource_group" "security" {
  name     = "rg-${local.name}-security"
  location = var.location
  tags     = local.tags
}

resource "azurerm_resource_group" "data" {
  name     = "rg-${local.name}-data"
  location = var.location
  tags     = local.tags
}
