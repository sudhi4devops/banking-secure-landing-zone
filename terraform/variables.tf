variable "prefix" {
  description = "Short name used in every resource name"
  type        = string
  default     = "bank"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "location" {
  description = "Primary region. QCB data residency: customer data stays in Qatar."
  type        = string
  default     = "qatarcentral"

  validation {
    condition     = var.location == "qatarcentral"
    error_message = "Regulated workloads must be deployed in Qatar Central (QCB data residency)."
  }
}

variable "hub_cidr" {
  description = "Hub VNet address space"
  type        = string
  default     = "10.60.0.0/22"
}

variable "spoke_cidr" {
  description = "Cardholder-data-environment (CDE) spoke address space"
  type        = string
  default     = "10.61.0.0/22"
}

variable "sql_admin_group_object_id" {
  description = "Entra ID group that administers Azure SQL (no SQL logins are allowed)"
  type        = string
}

variable "sql_admin_group_name" {
  description = "Display name of the SQL admin group"
  type        = string
}

variable "security_contact_email" {
  description = "Receives Defender for Cloud alerts"
  type        = string
}

variable "audit_retention_days" {
  description = "WORM retention for audit logs (PCI DSS 10.5.1 requires at least one year)"
  type        = number
  default     = 400

  validation {
    condition     = var.audit_retention_days >= 365
    error_message = "Audit logs must be retained for at least 365 days."
  }
}

variable "allowed_egress_fqdns" {
  description = "The only internet destinations the CDE may reach (through Azure Firewall)"
  type        = list(string)
  default = [
    "login.microsoftonline.com",
    "management.azure.com",
    "*.vault.azure.net",
    "api.paymentgateway.example.com",
  ]
}
