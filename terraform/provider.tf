terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
  # CHANGED: Removed hardcoded key = "terraform.tfstate".
  # Previously every POC deployed from this template wrote its state to the
  # same Azure Blob ("tfstate/terraform.tfstate"), causing state collisions
  # when two POCs were deployed simultaneously.
  #
  # FIX: The 'key' is now passed dynamically at 'terraform init' time using
  # the -backend-config flag, so each POC gets its own isolated state blob:
  #
  #   terraform init -backend-config="key=<app_name>/terraform.tfstate"
  #
  # Example for two separate POCs:
  #   terraform init -backend-config="key=poc-team-a/terraform.tfstate"
  #   terraform init -backend-config="key=poc-team-b/terraform.tfstate"
  #
  # This creates separate blobs in the same container:
  #   tfstate/poc-team-a/terraform.tfstate   <-- POC 1 state (isolated)
  #   tfstate/poc-team-b/terraform.tfstate   <-- POC 2 state (isolated)
  #
  # The shared storage account and container remain the same — only the
  # state file path (key) changes per POC. No storage changes required.
  backend "azurerm" {
    resource_group_name  = "tfstate-rg"
    storage_account_name = "tfstatedeployfw2"
    container_name       = "tfstate"
    # key is intentionally omitted — must be supplied via -backend-config at init time
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}
