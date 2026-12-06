output "pool_name" {
  description = "Full name of the workload identity pool."
  value       = google_iam_workload_identity_pool.this.name
}

output "provider_name" {
  description = "Full provider name for GitHub Actions authentication."
  value       = google_iam_workload_identity_pool_provider.this.name
}

output "service_accounts" {
  description = "Managed service accounts by input key, with their resource name, email, and IAM member string."
  value = {
    for key, account in google_service_account.this : key => {
      name   = account.name
      email  = account.email
      member = account.member
    }
  }
}
