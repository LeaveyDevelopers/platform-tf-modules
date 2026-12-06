mock_provider "google" {}

run "automatic_replication_and_accessors" {
  command = plan

  variables {
    project_id = "example-project"
    secrets = {
      example-database-url          = {}
      example-migrator-database-url = {}
    }
    accessor_members = {
      database = {
        secret_id = "example-database-url"
        member    = "serviceAccount:example-runtime@example-project.iam.gserviceaccount.com"
      }
      migrator = {
        secret_id = "example-migrator-database-url"
        member    = "serviceAccount:example-migrator@example-project.iam.gserviceaccount.com"
      }
    }
  }

  assert {
    condition     = length(google_secret_manager_secret.this) == 2 && alltrue([for secret in google_secret_manager_secret.this : length(secret.replication[0].auto) == 1 && length(secret.replication[0].user_managed) == 0])
    error_message = "Both secrets must use automatic replication."
  }

  assert {
    condition     = google_secret_manager_secret_iam_member.accessor["database"].secret_id == "example-database-url" && google_secret_manager_secret_iam_member.accessor["migrator"].member == var.accessor_members["migrator"].member
    error_message = "Each accessor must target the configured secret and identity."
  }

  assert {
    condition     = alltrue([for grant in google_secret_manager_secret_iam_member.accessor : grant.role == "roles/secretmanager.secretAccessor" && grant.project == "example-project"])
    error_message = "Accessor grants must retain the project and secret accessor role."
  }
}

run "explicit_replication_and_labels" {
  command = plan

  variables {
    secrets = {
      example-database-url = {
        labels            = { component = "example" }
        replica_locations = ["us-central1", "us-east1"]
      }
    }
  }

  assert {
    condition     = google_secret_manager_secret.this["example-database-url"].labels.component == "example" && length(google_secret_manager_secret.this["example-database-url"].replication[0].auto) == 0
    error_message = "Labels and user-managed replication must be retained."
  }

  assert {
    condition     = toset([for replica in google_secret_manager_secret.this["example-database-url"].replication[0].user_managed[0].replicas : replica.location]) == toset(["us-central1", "us-east1"])
    error_message = "Every configured replica location must be present."
  }
}
