variable "project_id" {
  description = "Project for the pool and provider. Null inherits the Google provider's project."
  type        = string
  default     = null
}

variable "pool_id" {
  description = "Workload Identity Pool ID."
  type        = string
}

variable "pool_display_name" {
  description = "Display name of the pool."
  type        = string
}

variable "pool_description" {
  description = "Description of the pool."
  type        = string
  default     = null
}

variable "provider_id" {
  description = "Workload Identity Pool provider ID."
  type        = string
}

variable "provider_display_name" {
  description = "Display name of the provider."
  type        = string
  default     = null
}

variable "attribute_mapping" {
  description = "Map of target attributes to CEL expressions evaluated against the GitHub token."
  type        = map(string)
}

variable "attribute_condition" {
  description = "CEL condition restricting accepted tokens to the intended GitHub repository or owner."
  type        = string
  nullable    = false

  validation {
    condition     = trimspace(var.attribute_condition) != ""
    error_message = "Provide an attribute condition that restricts accepted GitHub tokens."
  }
}

variable "service_accounts" {
  description = "Service accounts to create, keyed by a stable caller-chosen name."
  type = map(object({
    account_id   = string
    display_name = string
    project_id   = optional(string)
  }))
  default = {}
}

variable "bindings" {
  description = "Federated impersonation grants, keyed by a stable caller-chosen name. Specify either an account key or an existing service account resource name."
  type = map(object({
    account_key        = optional(string)
    service_account_id = optional(string)
    attribute          = string
    value              = string
  }))
  default = {}

  validation {
    condition = alltrue([
      for binding in values(var.bindings) :
      (binding.account_key == null) != (binding.service_account_id == null)
    ])
    error_message = "Each binding must specify exactly one of account_key or service_account_id."
  }
}
