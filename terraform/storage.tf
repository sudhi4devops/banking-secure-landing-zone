# Audit-log archive: CMK encryption, infrastructure (double) encryption, no shared keys,
# private endpoint only, and account-level immutability (WORM) so logs cannot be altered or deleted.

resource "azurerm_storage_account" "audit" {
  name                              = "st${var.prefix}audit${random_string.suffix.result}"
  location                          = var.location
  resource_group_name               = azurerm_resource_group.data.name
  account_tier                      = "Standard"
  account_replication_type          = "ZRS"
  account_kind                      = "StorageV2"
  min_tls_version                   = "TLS1_2"
  https_traffic_only_enabled        = true
  shared_access_key_enabled         = false
  public_network_access_enabled     = false
  allow_nested_items_to_be_public   = false
  infrastructure_encryption_enabled = true
  default_to_oauth_authentication   = true
  tags                              = local.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.cmk.id]
  }

  customer_managed_key {
    key_vault_key_id          = azurerm_key_vault_key.data["storage"].versionless_id
    user_assigned_identity_id = azurerm_user_assigned_identity.cmk.id
  }

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  immutability_policy {
    allow_protected_append_writes = true
    state                         = "Unlocked" # lock after the first audit cycle; locked policies cannot be shortened
    period_since_creation_in_days = var.audit_retention_days
  }

  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }

  depends_on = [azurerm_role_assignment.cmk_user]
}

resource "azurerm_private_endpoint" "audit_blob" {
  name                = "pe-${local.name}-audit-blob"
  location            = var.location
  resource_group_name = azurerm_resource_group.data.name
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.tags

  private_service_connection {
    name                           = "blob"
    private_connection_resource_id = azurerm_storage_account.audit.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "blob"
    private_dns_zone_ids = [azurerm_private_dns_zone.this["blob"].id]
  }
}
