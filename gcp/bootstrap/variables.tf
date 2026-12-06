variable "project_id" {
  description = "Project for API enablement and the state bucket. Null inherits the Google provider's project."
  type        = string
  default     = null
}

variable "services" {
  description = "Project service API names to enable. Each remains enabled when its Terraform resource is removed."
  type        = set(string)
}

variable "bucket_name" {
  description = "Globally unique name of the state bucket."
  type        = string
}

variable "location" {
  description = "Location of the state bucket."
  type        = string
}

variable "bucket_iam_members" {
  description = "State bucket IAM grants keyed by a stable caller-chosen name, optionally with IAM conditions."
  type = map(object({
    role   = string
    member = string
    condition = optional(object({
      title       = string
      expression  = string
      description = optional(string)
    }))
  }))
  default = {}
}

variable "budget" {
  description = "Optional budget configuration and additive billing account IAM grants."
  type = object({
    billing_account_id = string
    display_name       = string
    projects           = set(string)
    units              = string
    currency_code      = optional(string, "USD")
    thresholds = optional(list(object({
      threshold_percent = number
      spend_basis       = optional(string)
      })), [
      { threshold_percent = 0.5 },
      { threshold_percent = 0.9 },
      { threshold_percent = 1.0, spend_basis = "FORECASTED_SPEND" },
    ])
    iam_members = optional(map(object({
      role   = string
      member = string
    })), {})
  })
  default = null
}
