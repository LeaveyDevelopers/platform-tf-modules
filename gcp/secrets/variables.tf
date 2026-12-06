variable "project_id" {
  description = "Project hosting the secrets. Null inherits the provider project."
  type        = string
  default     = null
}

variable "secrets" {
  description = "Secret configurations keyed by secret_id. Empty replica_locations selects automatic replication."
  type = map(object({
    labels            = optional(map(string))
    replica_locations = optional(set(string), [])
  }))
}

variable "accessor_members" {
  description = "Secret accessor grants keyed by a stable caller-chosen name. Each secret_id must be a key in secrets."
  type = map(object({
    secret_id = string
    member    = string
  }))
  default = {}
}
