variable "app_name" {
  description = "Application name"
  type        = string
}

variable "port" {
  description = "Application port"
  type        = number
}

variable "subdomain" {
  description = "Subdomain for the application"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "East US"
}

variable "resource_group" {
  description = "Resource Group Name"
  type        = string
}

variable "acr_name" {
  description = "Azure Container Registry name"
  type        = string
}

# CHANGED: Replaced the single docker_image variable with two separate image
# tag variables — one per service. This allows the frontend and backend to be
# built, versioned, and deployed independently from different Dockerfiles.
variable "frontend_image_tag" {
  description = "Frontend image tag in ACR — built from frontend/Dockerfile (e.g. myapp-frontend:latest)"
  type        = string
  default     = "frontend:latest"
}

variable "backend_image_tag" {
  description = "Backend image tag in ACR — built from backend/Dockerfile (e.g. myapp-backend:latest)"
  type        = string
  default     = "backend:latest"
}
