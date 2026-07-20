# 🟧 AWS **IAM Identity Center** Terraform Module

> **Provisions a single IAM Identity Center (SSO) permission set together with its inline policy, managed-policy attachments, and principal→account assignments — a complete, least-privilege, short-lived-session workforce-access grant from one module call.** Built for the AWS provider **v6.x**.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC)](https://www.terraform.io)
[![aws](https://img.shields.io/badge/aws-6.x-FF9900)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![type](https://img.shields.io/badge/type-composite-8957E5)](#)
[![resources](https://img.shields.io/badge/resources-4-2E7D32)](#)

---

## 🧩 Overview

- 🔐 **One permission set, fully wired.** Creates `aws_ssoadmin_permission_set` plus everything that is meaningless without it: an optional inline policy, managed-policy attachments, and principal→account assignments.
- 🕒 **Short sessions by default.** `session_duration` defaults to **`PT1H`** (1 hour) — federated credentials expire fast, limiting exposure. Raise it only when a workload genuinely needs longer.
- 🧱 **Least-privilege by construction.** No wildcard policy is ever baked in; the caller supplies managed-policy ARNs (from `terraform-aws-iam-policy` or AWS-managed) and/or a single inline policy.
- 👥 **Group-first grants.** `account_assignments` default `principal_type` to `GROUP` — prefer group-based access over per-user grants.
- 🪪 **No long-lived keys.** Identity Center grants role-based, federated access across accounts — no IAM users, no static access keys.
- 🏷️ **Tags on the keystone.** `var.tags` flows to the permission set (the only taggable resource) and merges with provider `default_tags`; the merged set is surfaced as `tags_all`.
- 🌍 **Single home Region.** Identity Center is a regional control plane — no `region` variable; the caller's provider sets the home Region.

> 💡 **Why it matters:** Identity Center is the modern, role-free way to grant workforce access across an AWS Organization. A consistent, secure-by-default permission-set module keeps grants short-lived, least-privilege, and auditable across the whole estate — no IAM users, no static keys.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

`terraform-aws-iam-identity-center` is an **identity module** — it consumes policy ARNs from `terraform-aws-iam-policy`, an enabled Identity Center `instance_arn` (an account prerequisite), identity-store principals, and AWS Organizations account ids.

```mermaid
flowchart LR
 policy["terraform-aws-iam-policy<br/>managed policies"]
 org["AWS Organizations<br/>(target account ids)"]
 inst["IAM Identity Center instance<br/>(account prerequisite)"]
 idstore["Identity store / external IdP<br/>(users & groups)"]
 idc["terraform-aws-iam-identity-center<br/>permission set + assignments"]
 accts["Target AWS accounts<br/>(AWSReservedSSO roles)"]

 policy -->|"policy arn"| idc
 inst -->|"instance_arn"| idc
 idstore -->|"principal_id"| idc
 org -->|"target_id"| idc
 idc -->|"provisions roles"| accts

 style idc fill:#FF9900,color:#fff,stroke:#cc7a00,stroke-width:2px
```

---

## 🧬 What this module builds

```mermaid
flowchart TD
 subgraph mod["terraform-aws-iam-identity-center"]
 ps["aws_ssoadmin_permission_set.this<br/>(keystone)<br/>name + session_duration + relay_state"]
 inline["aws_ssoadmin_permission_set_inline_policy.this<br/>optional, guarded for_each (0 or 1)"]
 attach["aws_ssoadmin_managed_policy_attachment.this<br/>for_each managed_policy_arns"]
 assign["aws_ssoadmin_account_assignment.this<br/>for_each account_assignments"]
 end

 ps --> inline
 ps --> attach
 ps --> assign
 attach -.->|"depends_on (destroy ordering)"| assign

 style ps fill:#FF9900,color:#fff,stroke:#cc7a00,stroke-width:2px
 style inline stroke-dasharray: 5 5
```

| Resource | Count | Created when |
|---|---|---|
| `aws_ssoadmin_permission_set.this` | 1 | always (keystone) |
| `aws_ssoadmin_permission_set_inline_policy.this` | 0 or 1 | `inline_policy != null` |
| `aws_ssoadmin_managed_policy_attachment.this` | 0..N | one per `managed_policy_arns` entry |
| `aws_ssoadmin_account_assignment.this` | 0..N | one per `account_assignments` entry |

---

## ✅ Provider / Versions

| Requirement | Version |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/aws` | `>= 6.0, < 7.0` |

The module declares only a `required_providers` block (`providers.tf`) and inherits the configured provider. There is **no `provider {}` block** and **no credential variable** — credentials resolve through the standard AWS chain at the root/pipeline level (env vars → SSO/shared credentials → `assume_role` → instance profile / IRSA → OIDC web identity).

---

## 🔑 Required IAM Permissions

Least-privilege actions the **Terraform execution identity** needs to manage this module.

| Action | Required for | Notes |
|---|---|---|
| `sso:CreatePermissionSet`, `sso:DeletePermissionSet`, `sso:DescribePermissionSet`, `sso:UpdatePermissionSet` | Permission-set lifecycle | Core CRUD on the keystone |
| `sso:PutInlinePolicyToPermissionSet`, `sso:DeleteInlinePolicyFromPermissionSet`, `sso:GetInlinePolicyForPermissionSet` | Inline policy | Only when `inline_policy` is set/cleared |
| `sso:AttachManagedPolicyToPermissionSet`, `sso:DetachManagedPolicyFromPermissionSet`, `sso:ListManagedPoliciesInPermissionSet` | Managed-policy attachments | Customer-managed or AWS-managed by ARN |
| `sso:CreateAccountAssignment`, `sso:DeleteAccountAssignment`, `sso:ListAccountAssignments` | Account assignments | One per `account_assignments` entry |
| `sso:ProvisionPermissionSet`, `sso:DescribePermissionSetProvisioningStatus` | Re-provision after policy changes | Provider re-provisions to already-assigned accounts |
| `sso:TagResource`, `sso:UntagResource`, `sso:ListTagsForResource` | Permission-set tagging | Permission set is the only taggable resource |
| `iam:CreateRole`, `iam:AttachRolePolicy`, `iam:ListInstanceProfilesForRole`, `iam:GetSAMLProvider` | Role provisioning into target accounts | Identity Center provisions `AWSReservedSSO_*` roles on your behalf |

> ⚠️ **The execution identity must be a privileged Identity Center administrator.** In practice this runs as the **Organizations management account** or a **delegated Identity Center administrator** — assignments provision IAM roles into *target* accounts, which the service performs via its service-linked role.

> 🔒 Scope `sso:*PermissionSet*` actions to the specific `instance_arn` where possible, and require group-based principals (`principal_type = "GROUP"`) in your guardrails so individual-user grants are the exception, not the rule.

---

## 📋 AWS Prerequisites

- **Enabled IAM Identity Center instance — REQUIRED.** Identity Center must already be enabled for the account/organization and its `instance_arn` supplied as an input. **This module does not enable the instance** (a one-time, account-level setup). Format: `arn:aws:sso:::instance/ssoins-xxxxxxxxxxxxxxxx`.
- **Service-linked role:** `AWSServiceRoleForSSO` — auto-created when Identity Center is enabled; lets the service provision `AWSReservedSSO_*` IAM roles into target accounts.
- **Organization context.** For multi-account assignments the executing account must be the Organizations **management account** or a **delegated Identity Center administrator**, and every `target_id` must be a member account of the organization.
- **Identity store populated.** Principals (`principal_id` for `USER` / `GROUP`) must exist in the Identity Center directory or be synced from an external IdP (Entra ID, Okta, etc.) — this module references them by id, it does not create them.
- **Single home Region.** Identity Center is enabled in **one** home Region; manage this module with a provider configured for that Region (provider inheritance — no `region` variable). Up to **3 Regions** can be enabled per instance (adjustable).
- **Quotas** (per [Quotas and limits in IAM Identity Center](https://docs.aws.amazon.com/singlesignon/latest/userguide/limits.html)):
 - **3,500 permission sets** per Identity Center instance (adjustable); **500 provisioned permission sets** per AWS account (adjustable).
 - **1 inline policy** per permission set (hard limit — the module enforces this with a guarded `for_each`).
 - **25 AWS-managed + customer-managed policies** per permission set (hard limit). Note: because each assignment becomes an IAM role, the IAM **10-managed-policies-per-role** quota also applies in each target account — raise *Managed policies attached to an IAM role* via Service Quotas if you exceed it.
 - **32,768-byte** inline policy (**10,240** non-whitespace) per permission set.
 - **100 groups** assignable to a permission set per AWS account; **7,000 accounts** configurable per instance (adjustable).
 - Each assignment consumes an IAM role in the target account — monitor the **1,000-roles-per-account** IAM quota at scale.

---

## 📁 Module Structure

```
terraform-aws-iam-identity-center/
├── providers.tf # required_providers (aws >= 6.0, < 7.0); no provider block
├── variables.tf # name → instance_arn → optional config → child collections → tags
├── main.tf # aws_ssoadmin_permission_set.this + inline / attachment / assignment
├── outputs.tf # id + arn + permission_set_arn + name + assignments + tags_all
├── README.md # this file
└── SCOPE.md # in/out-of-scope, IAM permissions, prerequisites, gotchas
```

---

## ⚙️ Quick Start

Smallest working call — a read-only permission set granting one group access to one account:

```hcl
module "readonly_access" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-readonly"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]

  account_assignments = {
    platform-team-sandbox = {
      principal_id = "90671234-abcd-ef01-2345-6789abcdef01" # group id from the identity store
      target_id    = "123456789012"                         # target AWS account id
    }
  }

  tags = {
    Environment = "sandbox"
    CostCenter  = "1234"
  }
}
```

---

## 🔌 Cross-Module Contract

### Consumes

| Input | Type | Source module |
|---|---|---|
| `instance_arn` | `string` (SSO instance ARN) | account prerequisite (enabled IAM Identity Center instance) |
| `managed_policy_arns` | `set(string)` (policy ARNs) | `terraform-aws-iam-policy` / AWS-managed |
| `account_assignments[*].principal_id` | `string` (identity-store id) | Identity Center directory / external IdP |
| `account_assignments[*].target_id` | `string` (AWS account id) | AWS Organizations |

> The Identity Center **instance** itself is enabled outside this module and consumed by ARN — it is never created here.

### Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Permission-set id (`<permission_set_arn>,<instance_arn>` composite) | import / internal references |
| `arn` | Permission-set ARN `arn:aws:sso:::permissionSet/<instance-id>/<ps-id>` — the cross-resource reference type | account assignments, audit, further grants |
| `permission_set_arn` | Permission-set ARN (alias of `arn`) | assignment wiring |
| `name` | Permission-set name | console / audit |
| `instance_arn` | Identity Center instance ARN | governance |
| `session_duration` | ISO-8601 session duration in effect | governance/audit |
| `created_date` | Creation timestamp (RFC3339) | audit |
| `inline_policy_attached` | Whether an inline policy is managed | inspection |
| `attached_managed_policy_arns` | Set of attached managed-policy ARNs | inspection |
| `account_assignment_ids` | Map of assignment keys → assignment ids | governance/audit |
| `tags_all` | All tags incl. provider `default_tags` (resource tags win) | governance/audit |

---

## 📚 Example Library

<details>
<summary><strong>1 · Minimal — managed policy + one group assignment</strong></summary>

```hcl
module "readonly" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-readonly"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]

  account_assignments = {
    sandbox = {
      principal_id = "90671234-abcd-ef01-2345-6789abcdef01"
      target_id    = "123456789012"
    }
  }
}
```
</details>

<details>
<summary><strong>2 · AdministratorAccess for a platform group (one account)</strong></summary>

```hcl
module "admin" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-admin"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"
  description  = "Full admin for the platform engineering group"

  managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]

  account_assignments = {
    platform-prod = {
      principal_id = "90671234-abcd-ef01-2345-6789abcdef01"
      target_id    = "123456789012"
    }
  }
}
```
</details>

<details>
<summary><strong>3 · Inline least-privilege policy (no managed policy)</strong></summary>

```hcl
module "s3_reader" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-s3-reader"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  inline_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:ListBucket"]
      Resource = ["arn:aws:s3:::casey-reports", "arn:aws:s3:::casey-reports/*"]
    }]
  })

  account_assignments = {
    reports-readers = {
      principal_id = "90671234-abcd-ef01-2345-6789abcdef01"
      target_id    = "123456789012"
    }
  }
}
```
</details>

<details>
<summary><strong>4 · Customer-managed policy wired from <code>terraform-aws-iam-policy</code></strong></summary>

```hcl
module "data_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-policy?ref=v1.0.0"
  name   = "casey-data-read"
  policy = data.aws_iam_policy_document.data_read.json
}

module "data_access" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-data-read"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = [module.data_policy.arn] # least-privilege, customer-managed

  account_assignments = {
    analysts = {
      principal_id = "90671234-abcd-ef01-2345-6789abcdef01"
      target_id    = "123456789012"
    }
  }
}
```
</details>

<details>
<summary><strong>5 · One permission set fanned out across multiple accounts</strong></summary>

```hcl
module "readonly_org" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-org-readonly"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]

  # Same group, three accounts — keys are stable caller strings.
  account_assignments = {
    prod = { principal_id = local.auditors_group_id, target_id = "111111111111" }
    stg  = { principal_id = local.auditors_group_id, target_id = "222222222222" }
    dev  = { principal_id = local.auditors_group_id, target_id = "333333333333" }
  }
}
```
</details>

<details>
<summary><strong>6 · Mixed principals — a group and a break-glass user</strong></summary>

```hcl
module "break_glass" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-break-glass"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]

  account_assignments = {
    oncall-group = {
      principal_id = local.oncall_group_id # default principal_type = GROUP
      target_id    = "123456789012"
    }
    incident-commander = {
      principal_id   = local.ic_user_id
      principal_type = "USER" # explicit per-user grant — the exception
      target_id      = "123456789012"
    }
  }
}
```
</details>

<details>
<summary><strong>7 · Longer session for an interactive console workload (opt-out)</strong></summary>

```hcl
module "console_power" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name             = "casey-power-user"
  instance_arn     = "arn:aws:sso:::instance/ssoins-0123456789abcdef"
  session_duration = "PT8H" # opt-out of the PT1H default for a full working day

  managed_policy_arns = ["arn:aws:iam::aws:policy/PowerUserAccess"]

  account_assignments = {
    builders = { principal_id = local.builders_group_id, target_id = "123456789012" }
  }
}
```
</details>

<details>
<summary><strong>8 · Relay state — land users on a specific console page</strong></summary>

```hcl
module "billing_view" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-billing-view"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = ["arn:aws:iam::aws:policy/job-function/Billing"]
  relay_state         = "https://console.aws.amazon.com/billing/home#/bills"

  account_assignments = {
    finance = { principal_id = local.finance_group_id, target_id = "123456789012" }
  }
}
```
</details>

<details>
<summary><strong>9 · Managed policy + inline boundary statement combined</strong></summary>

```hcl
module "scoped_admin" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-scoped-admin"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = ["arn:aws:iam::aws:policy/PowerUserAccess"]

  # Inline deny pins the grant to a single Region.
  inline_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Deny"
      NotAction = ["iam:*", "sts:*", "sso:*"]
      Resource  = "*"
      Condition = { StringNotEquals = { "aws:RequestedRegion" = "us-east-1" } }
    }]
  })

  account_assignments = {
    builders = { principal_id = local.builders_group_id, target_id = "123456789012" }
  }
}
```
</details>

<details>
<summary><strong>10 · Tags (merge with provider <code>default_tags</code>)</strong></summary>

```hcl
# Caller's provider block owns default_tags; the module never sets it.
provider "aws" {
  region = "us-east-1" # the Identity Center home Region
  default_tags { tags = { Owner = "platform", ManagedBy = "terraform" } }
}

module "tagged_ps" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-tagged"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]

  tags = {
    Environment = "prod" # resource tag — wins over default_tags on key conflict
    DataClass   = "internal"
  }
}

# module.tagged_ps.tags_all == { Owner, ManagedBy, Environment, DataClass }
# Only the permission set is tagged — assignments and attachments are not taggable.
```
</details>

<details>
<summary><strong>11 · Permission set with no assignments yet (provision later)</strong></summary>

```hcl
module "staged_ps" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-staged"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"
  description  = "Defined now; assignments added in a later change"

  managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
  # account_assignments omitted → permission set exists but grants no access yet
}
```
</details>

<details>
<summary><strong>12 · Discover the instance with a data source, then wire it</strong></summary>

```hcl
# Look up the (single) enabled Identity Center instance instead of hard-coding the ARN.
data "aws_ssoadmin_instances" "this" {}

module "lookup_ps" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-lookup"
  instance_arn = tolist(data.aws_ssoadmin_instances.this.arns)[0]

  managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]

  account_assignments = {
    sandbox = { principal_id = local.group_id, target_id = "123456789012" }
  }
}
```
</details>

<details>
<summary><strong>13 · Multiple managed policies on one permission set</strong></summary>

```hcl
module "ops_role" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name         = "casey-ops"
  instance_arn = "arn:aws:sso:::instance/ssoins-0123456789abcdef"

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/AmazonEC2ReadOnlyAccess",
    "arn:aws:iam::aws:policy/CloudWatchReadOnlyAccess",
    module.custom_ops_policy.arn, # customer-managed, from terraform-aws-iam-policy
  ]

  account_assignments = {
    ops = { principal_id = local.ops_group_id, target_id = "123456789012" }
  }
}
```
</details>

<details>
<summary><strong>14 · End-to-end composition — policy + permission set + org-wide grant</strong></summary>

```hcl
# Look up the enabled Identity Center instance.
data "aws_ssoadmin_instances" "this" {}

# Identity-store group id (synced from the external IdP).
data "aws_identitystore_group" "auditors" {
  identity_store_id = tolist(data.aws_ssoadmin_instances.this.identity_store_ids)[0]
  alternate_identifier {
    unique_attribute {
      attribute_path  = "DisplayName"
      attribute_value = "casey-auditors"
    }
  }
}

# Least-privilege customer-managed policy.
module "audit_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-policy?ref=v1.0.0"
  name   = "casey-audit-read"
  policy = data.aws_iam_policy_document.audit.json
}

# This module — permission set + assignments across the org.
module "auditor_access" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-identity-center?ref=v1.0.0"

  name             = "casey-auditor"
  instance_arn     = tolist(data.aws_ssoadmin_instances.this.arns)[0]
  description      = "Read-only audit access for the auditors group"
  session_duration = "PT1H" # secure default — short sessions

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/SecurityAudit",
    module.audit_policy.arn,
  ]

  account_assignments = {
    prod    = { principal_id = data.aws_identitystore_group.auditors.group_id, target_id = "111111111111" }
    staging = { principal_id = data.aws_identitystore_group.auditors.group_id, target_id = "222222222222" }
    dev     = { principal_id = data.aws_identitystore_group.auditors.group_id, target_id = "333333333333" }
  }

  tags = { Environment = "multi", DataClass = "internal" }
}
```
</details>

---

## 📥 Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `name` | `string` | — **required** | Permission-set name. **FORCE-NEW.** 1–32 chars, `+=,.@_-` allowed. |
| `instance_arn` | `string` (ARN) | — **required** | Identity Center instance ARN. **FORCE-NEW.** `arn:aws:sso:::instance/...`. |
| `description` | `string` | `null` | Human-readable purpose. ≤ 700 chars. |
| `session_duration` | `string` (ISO-8601) | `"PT1H"` | Federated session length, `PT1H`–`PT12H`. Secure default = 1 hour. |
| `relay_state` | `string` | `null` | Console landing URL after federation. |
| `inline_policy` | `string` (JSON) | `null` | Single inline policy (Identity Center allows at most one). |
| `managed_policy_arns` | `set(string)` | `[]` | Managed-policy ARNs to attach (≤ 25, AWS-managed + customer-managed). |
| `account_assignments` | `map(object({ principal_id, principal_type, target_id, target_type }))` | `{}` | Principal→account grants, keyed by stable caller string. **FORCE-NEW per field.** |
| `tags` | `map(string)` | `{}` | Tags for the permission set (merge with `default_tags`). |

See `variables.tf` for full heredoc schemas and validation rules.

---

## 🧾 Outputs

| Name | Description |
|---|---|
| `id` | Permission-set id (`<permission_set_arn>,<instance_arn>` composite). |
| `arn` | Permission-set ARN (cross-resource reference type). |
| `permission_set_arn` | Permission-set ARN (alias of `arn`). |
| `name` | Permission-set name. |
| `instance_arn` | Identity Center instance ARN. |
| `session_duration` | ISO-8601 session duration in effect. |
| `created_date` | Creation timestamp (RFC3339). |
| `inline_policy_attached` | Whether an inline policy is managed (`bool`). |
| `attached_managed_policy_arns` | Set of attached managed-policy ARNs. |
| `account_assignment_ids` | Map of assignment keys → assignment ids. |
| `tags_all` | All tags incl. provider `default_tags` (resource tags win). |

---

## 🧠 Architecture Notes

- **ARN format:** the permission-set ARN is `arn:aws:sso:::permissionSet/<instance-id>/ps-<id>` — note the **empty account/region segments** (`sso:::`); Identity Center ARNs are not account-scoped. Assignment ids are comma-joined composites of principal id/type, target id/type, permission-set ARN, and instance ARN.
- **ID format:** the permission-set `id` is the composite `<permission_set_arn>,<instance_arn>` — this is also the `terraform import` form. The `arn` is the value you wire into assignments and downstream references.
- **Force-new fields:** `name` and `instance_arn` force replacement of the permission set. **Every field** of an `account_assignment` is force-new — changing a principal or target id destroys and recreates that assignment.
- **`tags` ↔ `tags_all` ↔ `default_tags`:** `var.tags` is applied **only to the permission set** — inline policies, managed-policy attachments, and account assignments are **not taggable**. `tags_all` is the provider-computed merge of resource tags over provider `default_tags`, with **resource tags winning** on key conflict. `default_tags` is configured in the caller's provider block — never inside this module.
- **Re-provisioning & eventual consistency:** after changing the inline or managed policies, Identity Center must **re-provision** the permission set to every already-assigned account. The provider triggers this, but propagation is **eventually consistent** — newly granted access may take a short while to appear in assigned accounts.
- **Destroy ordering:** account assignments must be removed before the permission set can be deleted, and the module's `depends_on` removes managed-policy attachments after assignments (detaching an attachment re-provisions the set to all accounts, so assignments are torn down first). The resource graph enforces this — no manual ordering needed.
- **Each assignment is an IAM role.** Identity Center provisions an `AWSReservedSSO_<name>_<hash>` role into each target account per assignment. These count against the target account's IAM role and managed-policy-per-role quotas.
- **Single home Region:** Identity Center is a regional control plane. Manage all of its resources with **one provider** configured for the home Region. This is **not** a us-east-1 global-service case — there is no region-pinned alias requirement, but every Identity Center module call must target the same home Region.

---

## 🧱 Design Principles

Secure-by-default posture and every opt-out, explicitly:

| Posture | Default | Opt-out |
|---|---|---|
| Session duration | `PT1H` (1 hour) — short-lived federated credentials | raise `session_duration` (ISO-8601, ≤ `PT12H`) |
| Access model | permission set + assignment — federated, **no IAM users, no static keys** | n/a (architectural) |
| Principal type | `GROUP` (group-based grants preferred) | set `principal_type = "USER"` per assignment |
| Permissions | least-privilege managed/inline supplied by caller; **no wildcard baked in** | caller supplies policy ARNs / JSON |
| Inline policy | `null` (none) | set `inline_policy` (one max) |
| Relay state | `null` (default portal landing) | set `relay_state` |
| Region | none (provider inheritance, single home Region) | n/a |

> Permission sets hold **no data at rest**, so encryption defaults are N/A. The secure posture here is **short sessions + least-privilege + group-based, federated access**. Document each opt-out in your root module so reviewers can see what was loosened.

Other principles:
- **One composite, one keystone.** The permission set owns only the resources meaningless without it (inline policy, attachments, assignments). Managed policies referenced by ARN are authored by `terraform-aws-iam-policy`; the Identity Center instance is enabled out-of-band — keeping blast radius to a single permission set and its grants.
- **`for_each`, never `count`,** for child collections — assignments keyed by stable caller strings so reorders don't churn the plan; the inline policy uses a guarded `for_each` (`{ this =... }` or `{}`).
- **Primary outputs `id` + `arn`**, plus `name`, `account_assignment_ids`, and `tags_all`.

---

## 🚀 Runbook

```powershell
# Validate without backend or credentials
terraform init -backend=false
terraform validate
terraform fmt -check
```

> `plan` / `apply` require valid AWS credentials (profile / SSO / OIDC) resolved through the standard provider chain, the IAM actions listed above, and a provider configured for the Identity Center **home Region**. The executing identity must be the Organizations management account or a delegated Identity Center administrator.

---

## 🧪 Testing

- `terraform init -backend=false && terraform validate` — schema + reference integrity.
- `terraform fmt -check` — canonical formatting.
- `terraform plan` against a sandbox Identity Center instance to confirm the permission set, attachments, inline policy, and assignments materialize as expected.
- Assert `module.<name>.arn`, `account_assignment_ids`, and `tags_all` in your root-module test harness.
- Validation-block coverage: bad `name` length/charset, non-SSO `instance_arn`, out-of-range `session_duration`, non-IAM `managed_policy_arns`, malformed `account_assignments` (bad `principal_type`, non-12-digit `target_id`).

---

## 💬 Example Output

```text
module.auditor_access.aws_ssoadmin_permission_set.this: Creation complete after 3s [id=arn:aws:sso:::permissionSet/ssoins-0123456789abcdef/ps-abc123,arn:aws:sso:::instance/ssoins-0123456789abcdef]
module.auditor_access.aws_ssoadmin_managed_policy_attachment.this["arn:aws:iam::aws:policy/SecurityAudit"]: Creation complete
module.auditor_access.aws_ssoadmin_account_assignment.this["prod"]: Creation complete after 21s

Outputs:
arn = "arn:aws:sso:::permissionSet/ssoins-0123456789abcdef/ps-abc123def456"
name = "casey-auditor"
session_duration = "PT1H"
account_assignment_ids = {
 "dev" = "..."
 "prod" = "..."
 "staging" = "..."
}
tags_all = { "DataClass" = "internal", "Environment" = "multi" }
```

---

## 🔍 Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `ConflictException: Permission set with name … already exists` | Hard-coded `name` collides within the instance | Choose a unique `name`, or import the existing permission set |
| `ValidationException: Provided ARN is not valid` | `instance_arn` is not an `arn:aws:sso:::instance/...` ARN | Supply the real instance ARN, or look it up with `aws_ssoadmin_instances` |
| `AccessDeniedException` on `sso:CreateAccountAssignment` | Executing identity is not the management/delegated-admin account | Run from the Organizations management account or a delegated Identity Center administrator |
| Newly granted access not visible in a target account | Re-provisioning eventual consistency | Wait briefly and refresh the access portal; check `DescribePermissionSetProvisioningStatus` |
| `LimitExceededException` attaching policies | Exceeded 25 managed policies / IAM 10-per-role quota | Reduce attachments or raise *Managed policies attached to an IAM role* via Service Quotas in the target account |
| Assignment fails with IAM `NoSuchEntity` / role provisioning error | Target account missing the SSO service-linked role or IAM role quota hit | Confirm `AWSServiceRoleForSSO` exists; monitor the 1,000-roles-per-account IAM quota |
| `principal_id` rejected / no access materializes | Used the wrong id (username vs identity-store GUID) | Use the identity-store **group/user id** (GUID), not the display name — look it up with `aws_identitystore_group` |
| Tag drift on every plan | A tag also set by provider `default_tags` with a different value | Let resource tags win, or remove the overlap from `default_tags` |
| Destroy fails / hangs on the permission set | Assignments still provisioned in accounts | The resource graph removes assignments first; re-run apply/destroy — do not delete out-of-band |

---

## 🔗 Related Docs

- [Quotas and limits in IAM Identity Center](https://docs.aws.amazon.com/singlesignon/latest/userguide/limits.html)
- [What is IAM Identity Center?](https://docs.aws.amazon.com/singlesignon/latest/userguide/what-is.html)
- [IAM roles created by IAM Identity Center](https://docs.aws.amazon.com/singlesignon/latest/userguide/identity-center-and-iam-roles.html)
- [Create a permission set](https://docs.aws.amazon.com/singlesignon/latest/userguide/howtocreatepermissionset.html)
- Terraform: [`aws_ssoadmin_permission_set`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_permission_set) · [`aws_ssoadmin_managed_policy_attachment`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_managed_policy_attachment) · [`aws_ssoadmin_account_assignment`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_account_assignment) · [`aws_ssoadmin_instances`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssoadmin_instances)
- Sibling modules: `terraform-aws-iam-policy`, `terraform-aws-iam-role`, `terraform-aws-iam-identity-provider`, `terraform-aws-iam-group`
- Module internals: `SCOPE.md`

---

> 🧡 *"Infrastructure as Code should be standardized, consistent, and secure."*
