###############################################################################
# Identity
###############################################################################

variable "name" {
 description = <<EOT
Name of the IAM Identity Center permission set. FORCE-NEW — changing this
destroys and recreates the permission set (and re-provisions every account
assignment that references it). Must be unique within the Identity Center
instance. Max 32 characters; letters, numbers, and the characters +=,.@_-.
EOT
 type = string

 validation {
 condition = can(regex("^[a-zA-Z0-9+=,.@_-]{1,32}$", var.name))
 error_message = "name must be 1-32 characters using only letters, numbers, and +=,.@_- (no spaces)."
 }
}

variable "instance_arn" {
 description = <<EOT
ARN of the IAM Identity Center (SSO) instance under which the permission set and
its assignments are created. FORCE-NEW. REQUIRED — the instance is an account
prerequisite enabled outside this module (this module does NOT enable Identity
Center). Format: arn:aws:sso:::instance/ssoins-xxxxxxxxxxxxxxxx.
EOT
 type = string

 validation {
 condition = can(regex("^arn:aws[a-zA-Z-]*:sso:::instance/", var.instance_arn))
 error_message = "instance_arn must be an IAM Identity Center instance ARN (arn:aws:sso:::instance/...)."
 }
}

###############################################################################
# Optional permission-set configuration
###############################################################################

variable "description" {
 description = "Human-readable description of the permission set's purpose. Max 700 characters."
 type = string
 default = null

 validation {
 condition = var.description == null || can(regex("^.{1,700}$", coalesce(var.description, "x")))
 error_message = "description must be 700 characters or fewer."
 }
}

variable "session_duration" {
 description = <<EOT
Length of time a federated session granted through this permission set stays
valid, as an ISO-8601 duration. SECURE DEFAULT: PT1H (1 hour) — short-lived
sessions limit credential exposure. Valid range is PT1H..PT12H; raise only when a
workload genuinely needs longer sessions. Examples: "PT1H", "PT4H", "PT12H".
EOT
 type = string
 default = "PT1H"

 validation {
 condition = can(regex("^PT(12H|(1[01]|[1-9])H([0-5]?[0-9]M)?)$", var.session_duration))
 error_message = "session_duration must be an ISO-8601 duration between PT1H and PT12H (e.g. PT1H, PT4H, PT8H30M, PT12H)."
 }
}

variable "relay_state" {
 description = <<EOT
Relay-state URL used to redirect users within the application during the
federation authentication process (e.g. a specific console landing page). Null
(default) sends users to the default AWS access portal landing page.
EOT
 type = string
 default = null
}

###############################################################################
# Attached permissions (child collections)
###############################################################################

variable "inline_policy" {
 description = <<EOT
Optional IAM inline policy embedded in the permission set, as a JSON-encoded
policy document (build it with jsonencode() or aws_iam_policy_document). Identity
Center allows at most ONE inline policy per permission set. Null (default) means
no inline policy. Supply least-privilege statements — no wildcard is baked in.
Changing this re-provisions the permission set to all assigned accounts.
EOT
 type = string
 default = null

 validation {
 condition = var.inline_policy == null || can(jsondecode(coalesce(var.inline_policy, "{}")))
 error_message = "inline_policy must be a valid JSON-encoded IAM policy document, or null."
 }
}

variable "managed_policy_arns" {
 description = <<EOT
Set of IAM managed-policy ARNs to attach to the permission set, each rendered as
one aws_ssoadmin_managed_policy_attachment. Supply least-privilege
customer-managed policies (from tf_mod_aws_iam_policy) or AWS-managed policy ARNs
(arn:aws:iam::aws:policy/...). AWS allows up to 20 managed policies per permission
set. Changing this re-provisions the permission set to all assigned accounts.
EOT
 type = set(string)
 default = []

 validation {
 condition = alltrue([for arn in var.managed_policy_arns: can(regex("^arn:aws[a-zA-Z-]*:iam::", arn))])
 error_message = "Every managed_policy_arns entry must be an IAM policy ARN (arn:aws:iam::...)."
 }
}

variable "account_assignments" {
 description = <<EOT
Map of principal->account assignments granting access through this permission
set, keyed by a stable caller-supplied string. Rendered as
aws_ssoadmin_account_assignment resources via for_each. Each assignment is
FORCE-NEW on every field. Assignments are not taggable.

 - principal_id: identity-store id (GUID) of the user or group. REQUIRED.
 - principal_type: "USER" or "GROUP" (default "GROUP" — prefer group-based grants).
 - target_id: 12-digit AWS account id to grant access to. REQUIRED.
 - target_type: assignment target type (default "AWS_ACCOUNT" — the only value).

 account_assignments = {
 platform-team-prod = {
 principal_id = "9067...e1f2" # group id from the identity store
 target_id = "123456789012"
 }
 }
EOT
 type = map(object({
 principal_id = string
 principal_type = optional(string, "GROUP")
 target_id = string
 target_type = optional(string, "AWS_ACCOUNT")
 }))
 default = {}

 validation {
 condition = alltrue([for a in values(var.account_assignments): contains(["USER", "GROUP"], a.principal_type)])
 error_message = "Each account_assignments principal_type must be either \"USER\" or \"GROUP\"."
 }

 validation {
 condition = alltrue([for a in values(var.account_assignments): a.target_type == "AWS_ACCOUNT"])
 error_message = "Each account_assignments target_type must be \"AWS_ACCOUNT\" (the only supported value)."
 }

 validation {
 condition = alltrue([for a in values(var.account_assignments): can(regex("^[0-9]{12}$", a.target_id))])
 error_message = "Each account_assignments target_id must be a 12-digit AWS account id."
 }
}

###############################################################################
# Universal tail
###############################################################################

variable "tags" {
 description = <<EOT
A map of tags to assign to the permission set (the only taggable resource in this
composite — inline-policy, managed-policy attachments, and account assignments are
not taggable). These merge with provider-level default_tags; resource tags win on
key conflict. The computed tags_all output reflects the merged set.
EOT
 type = map(string)
 default = {}
}
