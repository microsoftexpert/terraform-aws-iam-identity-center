###############################################################################
# Primary outputs (id + arn)
###############################################################################

output "id" {
 description = <<EOT
The permission-set id — the permission-set ARN and the SSO instance ARN,
separated by a comma (<permission_set_arn>,<instance_arn>). This composite form
is how the permission set is imported and referenced internally.
EOT
 value = aws_ssoadmin_permission_set.this.id
}

output "arn" {
 description = <<EOT
The ARN of the permission set (cross-resource reference type:
arn:aws:sso:::permissionSet/<instance-id>/<ps-id>). Consumed by account
assignments, managed-policy attachments, audit, and any caller wiring further
grants to this permission set.
EOT
 value = aws_ssoadmin_permission_set.this.arn
}

output "permission_set_arn" {
 description = "The permission-set ARN (alias of arn) — convenience for assignment wiring."
 value = aws_ssoadmin_permission_set.this.arn
}

output "name" {
 description = "The name of the permission set."
 value = aws_ssoadmin_permission_set.this.name
}

output "instance_arn" {
 description = "The ARN of the IAM Identity Center instance the permission set belongs to."
 value = aws_ssoadmin_permission_set.this.instance_arn
}

output "session_duration" {
 description = "The ISO-8601 session duration in effect for this permission set."
 value = aws_ssoadmin_permission_set.this.session_duration
}

output "created_date" {
 description = "The date the permission set was created (RFC3339)."
 value = aws_ssoadmin_permission_set.this.created_date
}

###############################################################################
# Attached permissions
###############################################################################

output "inline_policy_attached" {
 description = "Whether an inline policy is managed on this permission set."
 value = length(aws_ssoadmin_permission_set_inline_policy.this) > 0
}

output "attached_managed_policy_arns" {
 description = "Set of managed-policy ARNs attached to this permission set."
 value = toset([for a in aws_ssoadmin_managed_policy_attachment.this: a.managed_policy_arn])
}

###############################################################################
# Account assignments
###############################################################################

output "account_assignment_ids" {
 description = <<EOT
Map of account-assignment keys (the account_assignments map keys) to their
assignment ids. Each id is a comma-separated string of principal id/type, target
id/type, permission-set ARN, and instance ARN. Useful for governance and audit.
EOT
 value = { for k, a in aws_ssoadmin_account_assignment.this: k => a.id }
}

###############################################################################
# Tags
###############################################################################

output "tags_all" {
 description = "All tags on the permission set, including those inherited from provider default_tags (resource tags win on key conflict)."
 value = aws_ssoadmin_permission_set.this.tags_all
}
