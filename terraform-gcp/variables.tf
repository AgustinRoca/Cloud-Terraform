variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "innocenceproject-355019"
}

variable "region" {
  description = "Region to use"
  type        = string
  default     = "us-central1"
}

variable "zones" {
  description = "All the zones inside the region to use"
  type        = list(string)
  default     = ["us-central1-a", "us-central1-b", "us-central1-c"]
}

variable "gpus_cidr" {
  description = "IP CIDR range for GPU MIG subnet"
  type        = string
  default     = "10.0.0.0/24"
}

variable "gcp_service_list" {
  description = "The list of apis necessary for the project"
  type        = list(string)
  default = [
    "compute.googleapis.com",
    "cloudfunctions.googleapis.com",
    "containerregistry.googleapis.com",
    "cloudbuild.googleapis.com"
  ]
}

variable "alert_sender_email" {
  description = "Gmail address the warning-email function sends from"
  type        = string
}

variable "alert_sender_password" {
  description = "App password of the sender Gmail account"
  type        = string
  sensitive   = true
}

variable "alert_receiver_emails" {
  description = "Comma-separated list of addresses that receive the warning email"
  type        = string
}

variable "bucket_owner_email" {
  description = "Google account that gets roles/storage.legacyBucketOwner on the Cloud Function input bucket"
  type        = string
}
