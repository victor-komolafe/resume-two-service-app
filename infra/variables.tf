variable "resource_group_name" {
  description = "Existing, empty resource group that Terraform fills."
  type        = string
  default     = "rg-resume-app"
}

variable "suffix" {
  description = "Short unique suffix for globally unique names (registry, key vault)."
  type        = string
  default     = "vk2026"
}

variable "image_tag" {
  description = "Tag of the images to run. The pipeline passes the git commit SHA."
  type        = string
  default     = "latest"
}

variable "alert_email" {
  description = "Optional email address for alert notifications. Leave empty for none."
  type        = string
  default     = ""
}
