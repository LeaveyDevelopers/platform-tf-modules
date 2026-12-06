resource "google_artifact_registry_repository" "this" {
  for_each = var.create_repository ? { repository = var.repository_id } : {}

  project                = var.project_id
  location               = var.location
  repository_id          = each.value
  description            = var.description
  format                 = "DOCKER"
  cleanup_policy_dry_run = var.cleanup_policy_dry_run

  dynamic "cleanup_policies" {
    for_each = var.cleanup_policies
    content {
      id     = cleanup_policies.key
      action = cleanup_policies.value.action

      dynamic "condition" {
        for_each = cleanup_policies.value.condition == null ? [] : [cleanup_policies.value.condition]
        content {
          tag_state  = condition.value.tag_state
          older_than = condition.value.older_than
        }
      }

      dynamic "most_recent_versions" {
        for_each = cleanup_policies.value.most_recent_versions == null ? [] : [cleanup_policies.value.most_recent_versions]
        content {
          keep_count = most_recent_versions.value.keep_count
        }
      }
    }
  }
}

resource "google_artifact_registry_repository_iam_member" "this" {
  for_each = var.iam_members

  project    = var.project_id
  location   = var.location
  repository = var.iam_repository != null ? var.iam_repository : (var.create_repository ? google_artifact_registry_repository.this["repository"].name : var.repository_id)
  role       = each.value.role
  member     = each.value.member

  depends_on = [google_artifact_registry_repository.this]
}
