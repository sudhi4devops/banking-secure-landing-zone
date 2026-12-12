# Control mapping

How the landing zone maps to the main requirements a Qatari bank's cloud platform is assessed against.
This is an engineering mapping for discussion, not a compliance certification.

## PCI DSS v4.0.1

| Requirement | Control in this repo |
|---|---|
| 1.2 / 1.3 Network security controls restrict traffic to and from the CDE | Hub-and-spoke; default-deny NSG; all CDE egress forced through Azure Firewall Premium with an FQDN allow-list |
| 1.4 No direct public access to the CDE | No public IPs in the spoke; Key Vault, Storage and SQL reachable only through private endpoints; Azure Policy denies public network access |
| 2.2 Secure configurations | TLS 1.2 minimum everywhere, shared keys disabled on storage, Entra-only auth on SQL |
| 3.5 / 3.6 / 3.7 Protect stored account data, key management | Customer-managed RSA-HSM keys in Key Vault Premium, automatic rotation policy, purge protection, separation of key-admin and key-user roles; storage infrastructure (double) encryption; SQL TDE with CMK; Azure Policy **Storage accounts should use customer-managed key for encryption** assigned subscription-wide in **Audit** mode (the built-in supports Audit only), so any storage account on Microsoft-managed keys shows as non-compliant |
| 5 / 11.5 Malware, intrusion detection | Firewall IDPS in **deny** mode, threat-intelligence deny, Defender for Cloud on all resource types |
| 7 / 8 Least privilege, strong authentication | RBAC-only Key Vault, managed identities instead of secrets, Entra ID groups for SQL admin |
| 10.2 / 10.3 / 10.5 Audit logging, protection, retention | All logs to a central workspace (365 days) and an **immutable (WORM)** storage archive (≥ 365 days, enforced by validation); SQL auditing; alert on key deletion |
| 12.3.3 Cryptographic inventory | All keys defined as code in `keyvault.tf` with type, size and rotation policy |

## QCB regulations

| Area | Control |
|---|---|
| Data residency (Data Handling & Protection Regulation) | `location` variable validated to `qatarcentral`; subscription-wide **Allowed locations** policy in Deny mode |
| Encryption and key custody (Cloud Computing Regulation, operational security) | Keys generated and held in HSM-backed Key Vault in-region, under the bank's control (CMK) |
| Logging and monitoring | Central security workspace, immutable archive, Defender for Cloud alerts to security operations |
| Business continuity | Zone-redundant firewall, storage (ZRS) and SQL Business Critical; see [banking-resilience-dr](https://github.com/sudhi4devops/banking-resilience-dr) |
| Change management | Every change is a pull request with automated security gates; production apply needs reviewer approval through a GitHub environment |
