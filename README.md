# Banking Secure Landing Zone: Azure, PCI DSS and QCB Aligned (Terraform)

![terraform](https://github.com/sudhi4devops/banking-secure-landing-zone/actions/workflows/terraform.yml/badge.svg)
![PCI DSS](https://img.shields.io/badge/PCI%20DSS-v4.0.1-1F3A5F)
![Region](https://img.shields.io/badge/region-Qatar%20Central-8A1538)

Terraform for the Azure foundation a bank's **cardholder data environment (CDE)** runs on. It has **no public
endpoints**, **all egress inspected**, **customer-managed HSM keys**, **immutable audit logs**, and guardrails
for **Qatar data residency** enforced by Azure Policy. Every change passes linting, a misconfiguration scan and
the bank's own policy-as-code gate before it can be planned.

## Architecture

```mermaid
flowchart TB
  subgraph QC["Azure Qatar Central (data residency enforced by policy)"]
    subgraph HUB["Hub VNet"]
      FW[Azure Firewall Premium<br/>IDPS deny · threat-intel deny<br/>FQDN allow-list egress]
    end
    subgraph CDE["CDE spoke VNet"]
      APP[snet-app<br/>default-deny NSG<br/>0.0.0.0/0 → firewall]
      PE[snet-private-endpoints]
    end
    KV[(Key Vault Premium<br/>RSA-HSM CMKs · rotation · purge protection)]
    SQL[(Azure SQL Business Critical<br/>TDE with CMK · Ledger · Entra-only)]
    ST[(Audit archive<br/>WORM immutability · CMK · double encryption)]
    LAW[(Security workspace<br/>365-day retention)]
  end
  APP --> FW --> NET((Approved FQDNs only))
  PE -.private link.- KV & SQL & ST
  KV & FW & SQL --> LAW
  LAW --> ALERT[Alert: key delete or purge → SecOps]
  POL[[Azure Policy: Allowed locations · PCI DSS v4 · deny public access · storage CMK audit]] -.governs.- QC
```

## Highlights

- **Encryption with keys the bank controls.** RSA-HSM 3072-bit keys in Key Vault **Premium** with an automatic
  rotation policy. Storage and SQL TDE use them through a user-assigned identity that can only *use* keys
  (Crypto Service Encryption User), never manage them. An Azure Policy assignment audits every storage
  account in the subscription for customer-managed key encryption.
- **Zero public exposure.** Key Vault, Storage and SQL have public access disabled and are reachable only
  through **private endpoints** with private DNS. Azure Policy **denies** anyone re-enabling public access.
- **Inspected, allow-listed egress.** The CDE's default route points at Azure Firewall **Premium** (IDPS and
  threat intelligence in deny mode), and only approved FQDNs on 443 are reachable.
- **Tamper-proof evidence.** Audit logs go to a workspace and to storage with **account-level immutability
  (WORM)**. A Terraform validation refuses retention under 365 days.
- **SQL Ledger** on the payments database gives a cryptographically verifiable history of every row change,
  with long-term backups for 7 years.
- **Data residency as code.** The `location` variable only accepts `qatarcentral`, and a subscription-wide
  **Allowed locations** policy in Deny mode stops anything being created elsewhere.
- **Continuous compliance.** The built-in **PCI DSS v4** initiative is assigned, and Defender for Cloud plans
  cover Key Vault, Storage, SQL, containers, VMs and ARM.
- **Delete protection.** `CanNotDelete` locks on the key vault and audit archive, and `prevent_destroy` on the
  ledger database.

See **[docs/control-mapping.md](docs/control-mapping.md)** for the PCI DSS v4.0.1 and QCB mapping.

## Pipeline

| Gate | Tool |
|---|---|
| Format and validate | `terraform fmt`, `terraform validate` |
| Lint (incl. Azure SKU and attribute checks) | tflint with the azurerm ruleset |
| Misconfiguration scan, fails on HIGH/CRITICAL | Trivy |
| Bank guardrails (tags, TLS, public access, NSG) | reusable gate from [devsecops-policy-as-code](https://github.com/sudhi4devops/devsecops-policy-as-code) |
| Plan on PR, apply on approval | OIDC to Azure; GitHub `prod` environment with required reviewers (four-eyes) |

## Deploy

```bash
cd terraform
terraform init
terraform plan -var-file=prod.tfvars -out tfplan
terraform apply tfplan
```

Consumers: [payments-api-encryption](https://github.com/sudhi4devops/payments-api-encryption) uses the
`payments-kek` key from this vault as its key-encryption key.

## License

MIT
