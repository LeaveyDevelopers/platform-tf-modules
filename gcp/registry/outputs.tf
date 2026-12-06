output "repository_id" {
  description = "Managed or existing repository ID."
  value       = var.create_repository ? google_artifact_registry_repository.this["repository"].repository_id : var.repository_id
}

output "repository_name" {
  description = "Managed repository resource name, or null when only IAM is managed."
  value       = var.create_repository ? google_artifact_registry_repository.this["repository"].name : null
}
