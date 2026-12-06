mock_provider "google" {}

run "website_cleanup" {
  command = plan

  variables {
    location               = "us-central1"
    repository_id          = "example-images"
    description            = "Example images"
    cleanup_policy_dry_run = false
    cleanup_policies = {
      keep-recent = {
        action               = "KEEP"
        most_recent_versions = { keep_count = 10 }
      }
      delete-old = {
        action    = "DELETE"
        condition = { tag_state = "ANY", older_than = "2592000s" }
      }
    }
    iam_members = {
      deploy = {
        role   = "roles/artifactregistry.writer"
        member = "serviceAccount:example-deploy@example-project.iam.gserviceaccount.com"
      }
    }
  }

  override_resource {
    target          = google_artifact_registry_repository.this["repository"]
    override_during = plan
    values = {
      name = "projects/example-project/locations/us-central1/repositories/example-images"
    }
  }

  assert {
    condition     = google_artifact_registry_repository.this["repository"].format == "DOCKER" && !google_artifact_registry_repository.this["repository"].cleanup_policy_dry_run
    error_message = "The Docker repository must apply cleanup policies."
  }

  assert {
    condition     = toset([for policy in google_artifact_registry_repository.this["repository"].cleanup_policies : policy.id]) == toset(["keep-recent", "delete-old"])
    error_message = "Cleanup policy IDs must be preserved."
  }

  assert {
    condition     = one([for policy in google_artifact_registry_repository.this["repository"].cleanup_policies : policy.most_recent_versions[0].keep_count if policy.id == "keep-recent"]) == 10 && one([for policy in google_artifact_registry_repository.this["repository"].cleanup_policies : policy.condition[0].older_than if policy.id == "delete-old"]) == "2592000s"
    error_message = "Cleanup settings must retain ten images and delete old versions after thirty days."
  }

  assert {
    condition     = google_artifact_registry_repository_iam_member.this["deploy"].role == "roles/artifactregistry.writer" && google_artifact_registry_repository_iam_member.this["deploy"].repository == google_artifact_registry_repository.this["repository"].name
    error_message = "IAM must preserve the caller's role and reference the managed repository name."
  }
}

run "external_repository" {
  command = plan

  variables {
    project_id        = "example-project"
    location          = "us-central1"
    repository_id     = "example-shared-images"
    create_repository = false
    iam_members = {
      deploy = {
        role   = "roles/artifactregistry.writer"
        member = "serviceAccount:example-deploy@example-project.iam.gserviceaccount.com"
      }
      run = {
        role   = "roles/artifactregistry.reader"
        member = "serviceAccount:example-runtime@example-project.iam.gserviceaccount.com"
      }
    }
  }

  assert {
    condition     = length(google_artifact_registry_repository.this) == 0 && length(google_artifact_registry_repository_iam_member.this) == 2
    error_message = "An external repository must receive IAM grants without creating a repository."
  }

  assert {
    condition     = google_artifact_registry_repository_iam_member.this["run"].repository == "example-shared-images" && google_artifact_registry_repository_iam_member.this["run"].project == "example-project"
    error_message = "External repository IAM must preserve the repository ID and project."
  }
}

run "provider_cleanup_defaults" {
  command = plan

  variables {
    location      = "us-central1"
    repository_id = "example-images"
  }

  assert {
    condition     = length(google_artifact_registry_repository.this["repository"].cleanup_policies) == 0 && length(google_artifact_registry_repository_iam_member.this) == 0
    error_message = "A repository with omitted cleanup and IAM settings must have neither."
  }
}
