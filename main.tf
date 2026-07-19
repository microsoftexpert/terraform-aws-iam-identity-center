###############################################################################
# Permission set (keystone)
#
# The permission set is the role-free, federated access grant template that
# Identity Center provisions into each assigned account. instance_arn and name
# are FORCE-NEW; changing either replaces the permission set and re-provisions
# every assignment. session_duration defaults to the short-lived PT1H.
###############################################################################

resource "aws_ssoadmin_permission_set" "this" {
 name = var.name
 instance_arn = var.instance_arn
 description = var.description
 session_duration = var.session_duration
 relay_state = var.relay_state

 tags = var.tags
}

###############################################################################
# Inline policy — at most one per permission set
#
# Guarded via for_each (no count): the "this" key materializes only when the
# caller supplies an inline_policy. Creating/updating it re-provisions the
# permission set to all assigned accounts.
###############################################################################

resource "aws_ssoadmin_permission_set_inline_policy" "this" {
 for_each = var.inline_policy != null ? { this = var.inline_policy }: {}

 instance_arn = var.instance_arn
 permission_set_arn = aws_ssoadmin_permission_set.this.arn
 inline_policy = each.value
}

###############################################################################
# Managed-policy attachments — one per ARN
###############################################################################

resource "aws_ssoadmin_managed_policy_attachment" "this" {
 for_each = var.managed_policy_arns

 instance_arn = var.instance_arn
 permission_set_arn = aws_ssoadmin_permission_set.this.arn
 managed_policy_arn = each.value
}

###############################################################################
# Account assignments — principal -> account grants
#
# for_each over a map keyed by a stable caller string. Every field is FORCE-NEW.
# depends_on the managed-policy attachments: destroying an attachment
# re-provisions the permission set to all accounts, so assignments must be
# removed first to guarantee correct delete ordering.
###############################################################################

resource "aws_ssoadmin_account_assignment" "this" {
 for_each = var.account_assignments

 instance_arn = var.instance_arn
 permission_set_arn = aws_ssoadmin_permission_set.this.arn

 principal_id = each.value.principal_id
 principal_type = each.value.principal_type
 target_id = each.value.target_id
 target_type = each.value.target_type

 depends_on = [aws_ssoadmin_managed_policy_attachment.this]
}
