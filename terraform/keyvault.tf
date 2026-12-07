# Key management: Premium Key Vault (HSM-backed keys), RBAC only, no public network access,
# purge protection, automatic key rotation. Customer-managed keys (CMK) for storage and SQL TDE.

resource "random_string" "suffix" {
  length  = 4
  upper   = false
  special = false
}

resource "azurerm_key_vault" "cmk" {
  name                          = "kv-${var.prefix}-${var.environment}-${random_string.suffix.result}"
  location                      = var.location
  resource_group_name           = azurerm_resource_group.security.name
  tenant_id                     = data.azurerm_client_config.current.tenant_id
  sku_name                      = "premium"
  enable_rbac_authorization     = true
  purge_protection_enabled      = true
  soft_delete_retention_days    = 90
  public_network_access_enabled = false
  tags                          = local.tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
}

resource "azurerm_private_endpoint" "key_vault" {
  name                = "pe-${local.name}-kv"
  location            = var.location
  resource_group_name = azurerm_resource_group.security.name
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.tags

  private_service_connection {
    name                           = "kv"
    private_connection_resource_id = azurerm_key_vault.cmk.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "vault"
    private_dns_zone_ids = [azurerm_private_dns_zone.this["vault"].id]
  }
}

# The pipeline identity creates keys; workloads only get "Crypto Service Encryption User"
resource "azurerm_role_assignment" "pipeline_crypto_officer" {
  scope                = azurerm_key_vault.cmk.id
  role_definition_name = "Key Vault Crypto Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_user_assigned_identity" "cmk" {
  name                = "id-${local.name}-cmk"
  location            = var.location
  resource_group_name = azurerm_resource_group.security.name
  tags                = local.tags
}

resource "azurerm_role_assignment" "cmk_user" {
  scope                = azurerm_key_vault.cmk.id
  role_definition_name = "Key Vault Crypto Service Encryption User"
  principal_id         = azurerm_user_assigned_identity.cmk.principal_id
}

resource "azurerm_key_vault_key" "data" {
  for_each = toset(["storage", "sql", "payments-kek"])

  name            = "cmk-${each.key}"
  key_vault_id    = azurerm_key_vault.cmk.id
  key_type        = "RSA-HSM"
  key_size        = 3072
  key_opts        = ["wrapKey", "unwrapKey"]
  expiration_date = timeadd(plantimestamp(), "17520h") # 2 years; the rotation policy renews keys well before

  rotation_policy {
    expire_after         = "P2Y"
    notify_before_expiry = "P30D"

    automatic {
      time_after_creation = "P1Y"
    }
  }

  lifecycle {
    ignore_changes = [expiration_date]
  }

  depends_on = [azurerm_role_assignment.pipeline_crypto_officer, azurerm_private_endpoint.key_vault]
}
