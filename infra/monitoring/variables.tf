variable "alert_email" {
  description = "Address that receives budget and alarm emails (set in terraform.tfvars, not committed)"
  type        = string
  sensitive   = true
}

variable "assistant_daily_limit" {
  description = "Most AI reports per day (UTC), to cap the cost of an alarm storm"
  type        = number
  default     = 10
}

variable "assistant_provider" {
  description = "AI behind the reports: none (free: evidence and runbook advice), anthropic (API key in SSM) or bedrock (needs a Bedrock quota)"
  type        = string
  default     = "none"

  validation {
    condition     = contains(["none", "anthropic", "bedrock"], var.assistant_provider)
    error_message = "Provider must be none, anthropic or bedrock."
  }
}

variable "github_repository" {
  description = "Public repository whose recent commits the assistant reads"
  type        = string
  default     = "onkarghugare08/save-poor-aws-serverless"
}

variable "monthly_budget_usd" {
  description = "Monthly AWS budget for the whole account, in US dollars"
  type        = number
  default     = 20
}

variable "name" {
  description = "Name prefix of the live stack to watch"
  type        = string
  default     = "ngo-prod"
}

variable "project" {
  description = "Short project name used in tags"
  type        = string
  default     = "ngo"
}

variable "region" {
  description = "AWS region of the live stack"
  type        = string
  default     = "ap-south-1"
}
