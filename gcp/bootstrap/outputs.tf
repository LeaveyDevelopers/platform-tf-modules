output "bucket_name" {
  description = "Name of the managed state bucket."
  value       = google_storage_bucket.this.name
}

output "enabled_project_id" {
  description = "The configured project_id after project API enablement. Remains null when inheriting the provider project."
  value       = var.project_id
  depends_on  = [google_project_service.enabled]
}
