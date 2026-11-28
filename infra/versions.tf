terraform {
  required_version = ">= 1.6"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.12"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Remote state in Azure Storage, so every pipeline run knows what already exists.
  # Account details are passed with -backend-config in the workflow; sign-in is
  # by OIDC (no storage keys).
  backend "azurerm" {
    use_oidc         = true
    use_azuread_auth = true
  }
}

provider "azurerm" {
  features {}

  # The deployer identity is only Owner of the app's resource group, so it cannot
  # register resource providers. They are registered once in bootstrap/bootstrap.sh.
  resource_provider_registrations = "none"
  use_oidc                        = true
}
