# Microsoft Defender for Cloud plans for every resource type in the CDE

locals {
  defender_plans = ["KeyVaults", "StorageAccounts", "SqlServers", "Arm", "Containers", "VirtualMachines"]
}

resource "azurerm_security_center_subscription_pricing" "plans" {
  for_each = toset(local.defender_plans)

  tier          = "Standard"
  resource_type = each.value
}

resource "azurerm_security_center_contact" "security" {
  name                = "security-operations"
  email               = var.security_contact_email
  alert_notifications = true
  alerts_to_admins    = true
}
