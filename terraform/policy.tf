# Guardrails at subscription scope: enforced by Azure itself, whatever tool or person deploys.

data "azurerm_subscription" "current" {}

data "azurerm_policy_definition" "allowed_locations" {
  display_name = "Allowed locations"
}

data "azurerm_policy_set_definition" "pci_dss_v4" {
  display_name = "PCI DSS v4"
}

data "azurerm_policy_definition" "kv_no_public" {
  display_name = "Azure Key Vault should disable public network access"
}

data "azurerm_policy_definition" "storage_no_public" {
  display_name = "Storage accounts should disable public network access"
}

data "azurerm_policy_definition" "storage_cmk" {
  display_name = "Storage accounts should use customer-managed key for encryption"
}

# QCB data residency: deny any resource outside Qatar Central
resource "azurerm_subscription_policy_assignment" "data_residency" {
  name                 = "qcb-data-residency"
  display_name         = "QCB data residency: Qatar Central only"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = data.azurerm_policy_definition.allowed_locations.id
  enforce              = true

  parameters = jsonencode({
    listOfAllowedLocations = { value = [var.location] }
  })

  non_compliance_message {
    content = "Regulated banking data must stay in Qatar (QCB Data Handling & Protection Regulation)."
  }
}

# PCI DSS v4 initiative: continuous compliance reporting in Defender for Cloud
resource "azurerm_subscription_policy_assignment" "pci_dss" {
  name                 = "pci-dss-v4"
  display_name         = "PCI DSS v4 (audit)"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = data.azurerm_policy_set_definition.pci_dss_v4.id
  location             = var.location

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_subscription_policy_assignment" "deny_public" {
  for_each = {
    keyvault = data.azurerm_policy_definition.kv_no_public.id
    storage  = data.azurerm_policy_definition.storage_no_public.id
  }

  name                 = "deny-public-${each.key}"
  display_name         = "Deny public network access (${each.key})"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = each.value

  parameters = jsonencode({
    effect = { value = "Deny" }
  })
}

# PCI DSS 3.5: storage must be encrypted with the bank's own keys, not Microsoft-managed ones.
# The built-in definition only supports Audit (or Disabled): non-compliant accounts are reported in
# Defender for Cloud rather than blocked. Creation-time enforcement is the policy-as-code gate in CI.
resource "azurerm_subscription_policy_assignment" "storage_cmk" {
  name                 = "storage-cmk"
  display_name         = "Storage accounts must use customer-managed keys (audit)"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = data.azurerm_policy_definition.storage_cmk.id

  parameters = jsonencode({
    effect = { value = "Audit" }
  })

  non_compliance_message {
    content = "Regulated data must be encrypted with a customer-managed key from the bank's Key Vault (PCI DSS 3.5)."
  }
}

# Resource locks: protect the key vault and audit archive from accidental deletion
resource "azurerm_management_lock" "key_vault" {
  name       = "do-not-delete"
  scope      = azurerm_key_vault.cmk.id
  lock_level = "CanNotDelete"
  notes      = "Holds customer-managed keys for regulated data"
}

resource "azurerm_management_lock" "audit" {
  name       = "do-not-delete"
  scope      = azurerm_storage_account.audit.id
  lock_level = "CanNotDelete"
  notes      = "Immutable audit-log archive (PCI DSS 10.5)"
}
