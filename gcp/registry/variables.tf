variable "project_id" {
  description = "Project for the repository and IAM. Null inherits the provider project."
  type        = string
  default     = null
}

variable "location" {
  description = "Artifact Registry location."
  type        = string
}

variable "repository_id" {
  description = "Repository ID, including when using an existing repository."
  type        = string
}

variable "description" {
  description = "Repository description."
  type        = string
  default     = null
}

variable "create_repository" {
  description = "Whether to create the repository. False manages only IAM on an existing repository."
  type        = bool
  default     = true
}

variable "cleanup_policy_dry_run" {
  description = "Whether cleanup policies run in dry-run mode. Null preserves the provider default."
  type        = bool
  default     = null
}

variable "cleanup_policies" {
  description = "Cleanup policies keyed by policy ID."
  type = map(object({
    action = string
    condition = optional(object({
      tag_state  = optional(string)
      older_than = optional(string)
    }))
    most_recent_versions = optional(object({
      keep_count = number
    }))
  }))
  default = {}
}

variable "iam_members" {
  description = "IAM grants keyed by a stable caller-chosen name."
  type = map(object({
    role   = string
    member = string
  }))
  default = {}
}

variable "iam_repository" {
  description = "Exact IAM repository argument. Null uses the managed repository name, or repository_id for an existing repository."
  type        = string
  default     = null
}
