variable "location" {
  description = "Contract value 'location'."
  type        = string
}

variable "frontend_subnet_id" {
  description = "Contract value 'frontend_subnet_id'."
  type        = string
}

variable "backend_subnet_id" {
  description = "Contract value 'backend_subnet_id'."
  type        = string
}

variable "db_subnet_id" {
  description = "Contract value 'db_subnet_id'."
  type        = string
}

variable "private_endpoints_subnet_id" {
  description = "Contract value 'private_endpoints_subnet_id'."
  type        = string
}

variable "resource_group_name" {
  description = "Contract value 'resource_group_name'."
  type        = string
}

variable "environment" {
  description = "Deployment environment name (e.g. dev, staging, prod). Used for resource tagging."
  type        = string
  default     = "dev"
}
