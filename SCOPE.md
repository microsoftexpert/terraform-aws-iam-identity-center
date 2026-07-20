# terraform-aws-iam-identity-center — SCOPE

Composite module for an AWS IAM Identity Center (SSO) permission set and its
account assignments. It owns a permission set, its inline and managed-policy
attachments, and the assignments that grant principals (users/groups) access to
target AWS accounts via that permission set — the modern, role-free way to grant
workforce access across an AWS Organization.

- **Module type:** Composite
- **Primary resource (keystone):** `aws_ssoadmin_permission_set.this`

## In-scope resources

The module manages **all** of the following (allow-list):

- `aws_ssoadmin_permission_set` — keystone (name, session duration, relay state)
- `aws_ssoadmin_permission_set_inline_policy` — optional inline policy on the permission set
- `aws_ssoadmin_managed_policy_attachment` — managed-policy attachments (`for_each` over ARNs)
- `aws_ssoadmin_account_assignment` — principal→account assignments (`for_each` over `map(object)`)

## Out-of-scope resources (consumed by reference)

Referenced by ARN/id, never created here:

- The **IAM Identity Center instance** — `instance_arn` (an account prerequisite; enabled outside this module)
- The **identity store** users/groups (`principal_id`) — managed in the Identity Center directory or an external IdP
- Managed policies attached by ARN — AWS-managed or `terraform-aws-iam-policy`
- A permissions-boundary / customer-managed policy reference — by name/ARN
- Target AWS accounts (`target_id`) — from AWS Organizations

## Consumes

| Input | Type | Source module |
|---|---|---|
| `instance_arn` | `string` (SSO instance ARN) | account prerequisite (enabled IAM Identity Center instance) |
| `managed_policy_arns` | `set(string)` (policy ARNs) | `terraform-aws-iam-policy` / AWS-managed |
| `account_assignments[*].principal_id` | `string` (identity store id) | Identity Center directory / external IdP |
| `account_assignments[*].target_id` | `string` (AWS account id) | AWS Organizations |

## Required IAM permissions

| Action | Required for |
|---|---|
| `sso:CreatePermissionSet`, `sso:DeletePermissionSet`, `sso:DescribePermissionSet`, `sso:UpdatePermissionSet` | Permission-set lifecycle |
| `sso:PutInlinePolicyToPermissionSet`, `sso:DeleteInlinePolicyFromPermissionSet`, `sso:GetInlinePolicyForPermissionSet` | Inline policy |
| `sso:AttachManagedPolicyToPermissionSet`, `sso:DetachManagedPolicyFromPermissionSet`, `sso:ListManagedPoliciesInPermissionSet` | Managed-policy attachments |
| `sso:CreateAccountAssignment`, `sso:DeleteAccountAssignment`, `sso:ListAccountAssignments` | Account assignments |
| `sso:ProvisionPermissionSet`, `sso:DescribePermissionSetProvisioningStatus` | Re-provision after policy changes |
| `sso:TagResource`, `sso:UntagResource`, `sso:ListTagsForResource` | Permission-set tagging |
| `iam:GetSAMLProvider`, `iam:ListInstanceProfilesForRole`, `iam:CreateRole`, `iam:AttachRolePolicy` | IAM Identity Center provisions roles into target accounts on your behalf |

- **Service-linked role:** Identity Center uses `AWSServiceRoleForSSO` and provisions
  IAM roles into target accounts when assignments are created; ensure the executing
  identity / Identity Center has the IAM permissions to provision those roles.

## AWS Prerequisites

- **Enabled IAM Identity Center instance — REQUIRED.** Identity Center must be enabled
  for the account/organization and its `instance_arn` supplied as an input. This module
  does **not** enable the instance.
- **Service-linked role:** `AWSServiceRoleForSSO` (auto-created when Identity Center is enabled).
- **Organization context:** for multi-account assignments, the account must be the
  Organizations management account or a delegated Identity Center administrator, and the
  `target_id` accounts must be in the organization.
- **Identity store populated:** principals (`principal_id` for `USER`/`GROUP`) must exist
  in the Identity Center directory or be synced from an external IdP.
- **Region:** Identity Center is enabled in a single home Region; manage this module
  with a provider configured for that Region (provider inheritance — no `region` variable).
- **Quotas** (per [IAM Identity Center limits](https://docs.aws.amazon.com/singlesignon/latest/userguide/limits.html)):
  3,500 permission sets per instance (adjustable); 500 provisioned permission sets per account
  (adjustable); **1 inline policy** per permission set (hard); **25 managed policies** per
  permission set (hard); 32,768-byte (10,240 non-whitespace) inline policy. Each assignment
  becomes an `AWSReservedSSO_*` IAM role in the target account, so the IAM 10-managed-policies-per-role
  and 1,000-roles-per-account quotas also apply.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Permission-set id (`<permission_set_arn>,<instance_arn>` composite) | references |
| `arn` | Permission-set ARN (`arn:aws:sso:::permissionSet/<instance>/<ps-id>`) — cross-resource reference type | account assignments, audit |
| `permission_set_arn` | Permission-set ARN (alias of `arn`) | assignment wiring |
| `name` | Permission-set name | console / audit |
| `account_assignment_ids` | Map of assignment keys → assignment ids | governance/audit |
| `tags_all` | All tags incl. provider `default_tags` | governance/audit |

## Provider gotchas

- **`instance_arn` is FORCE-NEW** on the permission set; the permission-set `name` is
  also force-new. Changing either replaces the resource.
- **Re-provisioning required.** After changing inline/managed policies, Identity Center
  must re-provision the permission set to already-assigned accounts; the provider handles
  provisioning, but propagation is **eventually consistent** and assignments may lag.
- **Assignment destroy ordering.** Account assignments must be removed before the
  permission set can be deleted; the resource graph enforces this.
- **`arn` is the cross-resource reference type.** Assignments reference the permission-set
  ARN and the instance ARN together.
- **Single home Region.** Identity Center is a regional control plane; manage all of its
  resources with one provider for the home Region.
- **`tags` vs `tags_all`.** `var.tags` flows to the permission set (assignments are not
  taggable); `tags_all` is the computed merge over provider `default_tags` (resource tags
  win). `default_tags` is the caller's concern.

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| Session duration | `PT1H` (1 hour) — short-lived | raise `session_duration` (ISO-8601, ≤ PT12H) |
| Access model | permission-set + assignment (no long-lived keys) | n/a |
| Permissions | least-privilege managed/inline supplied by caller; no wildcard baked in | n/a |
| Relay state | `null` | set `relay_state` |

> **Why it matters:** Identity Center grants federated, short-lived, role-based
> workforce access across accounts — no IAM users, no static keys — aligning with the
> Casey's federation-first posture.

## Design decisions

- One composite owns the permission set plus the attachments and assignments that are
  meaningless without it, so a caller provisions a complete access grant from one call.
- **Enabling the Identity Center instance is out of scope** (an account-level, one-time
  setup); `instance_arn` is consumed by reference, keeping the blast radius to a single
  permission set and its assignments.
- Assignments use `for_each` over a `map(object)` keyed by a stable caller string.
- No `region` variable — Identity Center is managed via provider inheritance for its home Region.
