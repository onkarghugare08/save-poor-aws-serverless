variable "github_subject_prefix" {
  description = "Repository part of the GitHub OIDC subject, with immutable IDs (gh api repos/OWNER/REPO/actions/oidc/customization/sub)"
  type        = string
  default     = "repo:onkarghugare08@181204241/save-poor-aws-serverless@1036688835"
}

variable "project" {
  description = "Short project name used in resource names"
  type        = string
  default     = "ngo"
}

variable "region" {
  description = "AWS region for the state bucket and the image repository"
  type        = string
  default     = "ap-south-1"
}
