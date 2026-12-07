output "key_vault_uri" {
  description = "Key Vault holding the customer-managed keys"
  value       = azurerm_key_vault.cmk.vault_uri
}

output "payments_kek_id" {
  description = "Key-encryption key for the payments API (versionless ID)"
  value       = azurerm_key_vault_key.data["payments-kek"].versionless_id
}

output "sql_server_fqdn" {
  description = "Resolves to the private endpoint inside the VNets"
  value       = azurerm_mssql_server.ledger.fully_qualified_domain_name
}

output "firewall_private_ip" {
  description = "Next hop for CDE egress"
  value       = azurerm_firewall.hub.ip_configuration[0].private_ip_address
}

output "security_workspace_id" {
  description = "Central security Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.security.id
}
