mock_provider "google" {}

run "environment_and_branch_bindings" {
  command = plan

  variables {
    pool_id               = "example-pool"
    pool_display_name     = "GitHub Actions"
    pool_description      = "GitHub Actions identities for the example repository."
    provider_id           = "example-provider"
    provider_display_name = "GitHub Actions"
    attribute_mapping = {
      "google.subject"        = "assertion.sub"
      "attribute.repository"  = "assertion.repository"
      "attribute.environment" = "has(assertion.environment) ? assertion.environment : 'none'"
      "attribute.deployment"  = "(has(assertion.environment) ? assertion.environment : 'none') + '@' + assertion.ref"
    }
    attribute_condition = "assertion.repository == 'example-owner/example-repository'"
    service_accounts = {
      plan   = { account_id = "example-plan", display_name = "Plan" }
      deploy = { account_id = "example-deploy", display_name = "Deploy" }
    }
    bindings = {
      plan   = { account_key = "plan", attribute = "environment", value = "example-env" }
      deploy = { account_key = "deploy", attribute = "deployment", value = "example-env@refs/heads/main" }
    }
  }

  override_resource {
    target          = google_iam_workload_identity_pool.this
    override_during = plan
    values = {
      name = "projects/123456789012/locations/global/workloadIdentityPools/example-pool"
    }
  }

  override_resource {
    target          = google_service_account.this["deploy"]
    override_during = plan
    values = {
      name = "projects/example-project/serviceAccounts/example-deploy@example-project.iam.gserviceaccount.com"
    }
  }

  assert {
    condition = (
      google_iam_workload_identity_pool.this.workload_identity_pool_id == var.pool_id &&
      google_iam_workload_identity_pool.this.description == var.pool_description &&
      google_iam_workload_identity_pool_provider.this.workload_identity_pool_provider_id == var.provider_id &&
      google_iam_workload_identity_pool_provider.this.display_name == var.provider_display_name &&
      google_iam_workload_identity_pool_provider.this.oidc[0].issuer_uri == "https://token.actions.githubusercontent.com" &&
      google_iam_workload_identity_pool_provider.this.attribute_mapping == var.attribute_mapping &&
      google_iam_workload_identity_pool_provider.this.attribute_condition == var.attribute_condition
    )
    error_message = "The GitHub OIDC pool and provider must preserve the configured IDs, names, mapping, and condition."
  }

  assert {
    condition = (
      google_service_account.this["deploy"].account_id == "example-deploy" &&
      google_service_account_iam_member.workload_identity["deploy"].service_account_id == google_service_account.this["deploy"].name &&
      google_service_account_iam_member.workload_identity["deploy"].role == "roles/iam.workloadIdentityUser" &&
      google_service_account_iam_member.workload_identity["deploy"].member == "principalSet://iam.googleapis.com/projects/123456789012/locations/global/workloadIdentityPools/example-pool/attribute.deployment/example-env@refs/heads/main" &&
      endswith(google_service_account_iam_member.workload_identity["plan"].member, "/attribute.environment/example-env")
    )
    error_message = "Plan and deploy must use their distinct environment and branch principal sets."
  }
}

run "numeric_repository_with_existing_account" {
  command = plan

  variables {
    project_id        = "example-project"
    pool_id           = "example-pool"
    pool_display_name = "GitHub example environment"
    provider_id       = "example-provider"
    attribute_mapping = {
      "google.subject"                = "assertion.sub"
      "attribute.repository_id"       = "assertion.repository_id"
      "attribute.repository_owner_id" = "assertion.repository_owner_id"
    }
    attribute_condition = "assertion.repository_id == '123456789' && assertion.repository_owner_id == '987654321'"
    bindings = {
      deploy = {
        service_account_id = "projects/example-project/serviceAccounts/example-deploy@example-project.iam.gserviceaccount.com"
        attribute          = "repository_id"
        value              = "123456789"
      }
    }
  }

  override_resource {
    target          = google_iam_workload_identity_pool.this
    override_during = plan
    values = {
      name = "projects/123456789012/locations/global/workloadIdentityPools/example-pool"
    }
  }

  assert {
    condition = (
      length(google_service_account.this) == 0 &&
      google_iam_workload_identity_pool_provider.this.project == var.project_id &&
      (google_iam_workload_identity_pool_provider.this.display_name == null || google_iam_workload_identity_pool_provider.this.display_name == "") &&
      google_iam_workload_identity_pool_provider.this.attribute_condition == var.attribute_condition &&
      google_service_account_iam_member.workload_identity["deploy"].service_account_id == var.bindings["deploy"].service_account_id &&
      endswith(google_service_account_iam_member.workload_identity["deploy"].member, "/attribute.repository_id/123456789")
    )
    error_message = "A repository-ID binding must target the existing account without creating another service account."
  }
}
