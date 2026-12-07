# Azure SQL for the payments ledger: Entra-only authentication, TDE with a customer-managed key,
# no public network access, auditing to Log Analytics.

resource "azurerm_mssql_server" "ledger" {
  name                                         = "sql-${local.name}-${random_string.suffix.result}"
  location                                     = var.location
  resource_group_name                          = azurerm_resource_group.data.name
  version                                      = "12.0"
  minimum_tls_version                          = "1.2"
  public_network_access_enabled                = false
  outbound_network_restriction_enabled         = true
  primary_user_assigned_identity_id            = azurerm_user_assigned_identity.cmk.id
  transparent_data_encryption_key_vault_key_id = azurerm_key_vault_key.data["sql"].id
  tags                                         = local.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.cmk.id]
  }

  azuread_administrator {
    login_username              = var.sql_admin_group_name
    object_id                   = var.sql_admin_group_object_id
    azuread_authentication_only = true
  }

  depends_on = [azurerm_role_assignment.cmk_user]
}

resource "azurerm_mssql_database" "ledger" {
  name                 = "payments-ledger"
  server_id            = azurerm_mssql_server.ledger.id
  sku_name             = "BC_Gen5_2" # Business Critical: zone-redundant replicas for HA
  zone_redundant       = true
  ledger_enabled       = true # SQL Ledger: cryptographically verifiable history of every change
  storage_account_type = "Zone"
  tags                 = local.tags

  short_term_retention_policy {
    retention_days = 35
  }

  long_term_retention_policy {
    weekly_retention  = "P12W"
    monthly_retention = "P12M"
    yearly_retention  = "P7Y"
    week_of_year      = 1
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_mssql_server_extended_auditing_policy" "ledger" {
  server_id              = azurerm_mssql_server.ledger.id
  log_monitoring_enabled = true
}

resource "azurerm_private_endpoint" "sql" {
  name                = "pe-${local.name}-sql"
  location            = var.location
  resource_group_name = azurerm_resource_group.data.name
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.tags

  private_service_connection {
    name                           = "sql"
    private_connection_resource_id = azurerm_mssql_server.ledger.id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "sql"
    private_dns_zone_ids = [azurerm_private_dns_zone.this["sql"].id]
  }
}
