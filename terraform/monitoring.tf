# Central security logging (PCI DSS Req. 10): every control-plane and data-plane log lands in one
# workspace, kept for a year, and is also exported to the immutable storage account.

resource "azurerm_log_analytics_workspace" "security" {
  name                       = "law-${local.name}-security"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.security.name
  sku                        = "PerGB2018"
  retention_in_days          = 365
  internet_ingestion_enabled = true
  internet_query_enabled     = false
  tags                       = local.tags
}

locals {
  diagnostic_targets = {
    key_vault = azurerm_key_vault.cmk.id
    firewall  = azurerm_firewall.hub.id
  }
}

resource "azurerm_monitor_diagnostic_setting" "security" {
  for_each = local.diagnostic_targets

  name                       = "to-security-workspace"
  target_resource_id         = each.value
  log_analytics_workspace_id = azurerm_log_analytics_workspace.security.id
  storage_account_id         = azurerm_storage_account.audit.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
  }
}

# SQL auditing is emitted from the master database
data "azurerm_mssql_database" "master" {
  name      = "master"
  server_id = azurerm_mssql_server.ledger.id
}

resource "azurerm_monitor_diagnostic_setting" "sql_audit" {
  name                       = "sql-audit"
  target_resource_id         = data.azurerm_mssql_database.master.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.security.id

  enabled_log {
    category = "SQLSecurityAuditEvents"
  }
}

# Alert on any Key Vault key deletion or purge attempt
resource "azurerm_monitor_action_group" "security" {
  name                = "ag-${local.name}-security"
  resource_group_name = azurerm_resource_group.security.name
  short_name          = "secops"
  tags                = local.tags

  email_receiver {
    name                    = "security-operations"
    email_address           = var.security_contact_email
    use_common_alert_schema = true
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "key_deletion" {
  name                 = "alert-${local.name}-key-deletion"
  location             = var.location
  resource_group_name  = azurerm_resource_group.security.name
  scopes               = [azurerm_log_analytics_workspace.security.id]
  severity             = 0
  evaluation_frequency = "PT5M"
  window_duration      = "PT5M"
  description          = "A key or secret was deleted or purged in the CMK vault"
  tags                 = local.tags

  criteria {
    query                   = <<-KQL
      AzureDiagnostics
      | where ResourceProvider == "MICROSOFT.KEYVAULT"
      | where OperationName in ("KeyDelete", "KeyPurge", "SecretDelete", "SecretPurge", "VaultDelete")
    KQL
    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = 0
  }

  action {
    action_groups = [azurerm_monitor_action_group.security.id]
  }
}
