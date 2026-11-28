data "azurerm_client_config" "current" {}

# The resource group is created empty once (bootstrap); everything inside it comes from here.
data "azurerm_resource_group" "rg" {
  name = var.resource_group_name
}

locals {
  location = data.azurerm_resource_group.rg.location
  rg       = data.azurerm_resource_group.rg.name

  # Non-secret Laravel settings shared by both containers.
  laravel_env = {
    APP_ENV        = "production"
    APP_DEBUG      = "false"
    LOG_CHANNEL    = "stderr"
    SESSION_DRIVER = "cookie"
    CACHE_STORE    = "array"
  }
}

# ---------------- Monitoring ----------------

resource "azurerm_log_analytics_workspace" "law" {
  name                = "log-resume-${var.suffix}"
  location            = local.location
  resource_group_name = local.rg
  sku                 = "PerGB2018"
  retention_in_days   = 30
}

resource "azurerm_application_insights" "ai" {
  name                = "appi-resume-${var.suffix}"
  location            = local.location
  resource_group_name = local.rg
  workspace_id        = azurerm_log_analytics_workspace.law.id
  application_type    = "web"
}

# ---------------- Container registry ----------------

resource "azurerm_container_registry" "acr" {
  name                = "acrresume${var.suffix}"
  location            = local.location
  resource_group_name = local.rg
  sku                 = "Basic"
  admin_enabled       = false # no registry password: pulls use the Managed Identity
}

# ---------------- Identity for the running containers ----------------

resource "azurerm_user_assigned_identity" "app" {
  name                = "id-resume-app-${var.suffix}"
  location            = local.location
  resource_group_name = local.rg
}

resource "azurerm_role_assignment" "app_acr_pull" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# ---------------- Key Vault ----------------

resource "azurerm_key_vault" "kv" {
  name                       = "kv-resume-${var.suffix}"
  location                   = local.location
  resource_group_name        = local.rg
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
}

# The pipeline's identity writes the secrets...
resource "azurerm_role_assignment" "deployer_kv_officer" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# ...and the containers' identity can only read them (least privilege).
resource "azurerm_role_assignment" "app_kv_user" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

# Role assignments take a minute or two to take effect.
resource "time_sleep" "rbac_propagation" {
  depends_on = [
    azurerm_role_assignment.deployer_kv_officer,
    azurerm_role_assignment.app_kv_user,
    azurerm_role_assignment.app_acr_pull,
  ]
  create_duration = "90s"
}

# Laravel's APP_KEY (encrypts cookies and sessions). Generated here and stored only in
# Key Vault and the protected Terraform state, never in the repository.
resource "random_bytes" "app_key" {
  length = 32
}

resource "azurerm_key_vault_secret" "app_key" {
  name         = "laravel-app-key"
  value        = "base64:${random_bytes.app_key.base64}"
  key_vault_id = azurerm_key_vault.kv.id
  depends_on   = [time_sleep.rbac_propagation]
}

# Application Insights connection string (contains the ingestion key).
resource "azurerm_key_vault_secret" "ai_conn" {
  name         = "appinsights-connection-string"
  value        = azurerm_application_insights.ai.connection_string
  key_vault_id = azurerm_key_vault.kv.id
  depends_on   = [time_sleep.rbac_propagation]
}

# ---------------- Container hosting ----------------

resource "azurerm_container_app_environment" "env" {
  name                       = "cae-resume-${var.suffix}"
  location                   = local.location
  resource_group_name        = local.rg
  log_analytics_workspace_id = azurerm_log_analytics_workspace.law.id
}

resource "azurerm_container_app" "api" {
  name                         = "ca-resume-api"
  container_app_environment_id = azurerm_container_app_environment.env.id
  resource_group_name          = local.rg
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }

  registry {
    server   = azurerm_container_registry.acr.login_server
    identity = azurerm_user_assigned_identity.app.id
  }

  # Key Vault reference: Container Apps fetches the value with the Managed Identity.
  secret {
    name                = "laravel-app-key"
    identity            = azurerm_user_assigned_identity.app.id
    key_vault_secret_id = azurerm_key_vault_secret.app_key.versionless_id
  }

  ingress {
    external_enabled = true
    target_port      = 8080
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = 0
    max_replicas = 3

    container {
      name   = "api"
      image  = "${azurerm_container_registry.acr.login_server}/resume-api:${var.image_tag}"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name        = "APP_KEY"
        secret_name = "laravel-app-key"
      }

      dynamic "env" {
        for_each = local.laravel_env
        content {
          name  = env.key
          value = env.value
        }
      }
    }

    # Scale OUT: add a replica for every 50 concurrent requests, up to 3.
    http_scale_rule {
      name                = "http-scale"
      concurrent_requests = "50"
    }
  }

  depends_on = [time_sleep.rbac_propagation]
}

resource "azurerm_container_app" "web" {
  name                         = "ca-resume-web"
  container_app_environment_id = azurerm_container_app_environment.env.id
  resource_group_name          = local.rg
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }

  registry {
    server   = azurerm_container_registry.acr.login_server
    identity = azurerm_user_assigned_identity.app.id
  }

  secret {
    name                = "laravel-app-key"
    identity            = azurerm_user_assigned_identity.app.id
    key_vault_secret_id = azurerm_key_vault_secret.app_key.versionless_id
  }

  secret {
    name                = "appinsights-connection-string"
    identity            = azurerm_user_assigned_identity.app.id
    key_vault_secret_id = azurerm_key_vault_secret.ai_conn.versionless_id
  }

  ingress {
    external_enabled = true
    target_port      = 8080
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = 0
    max_replicas = 3

    container {
      name   = "web"
      image  = "${azurerm_container_registry.acr.login_server}/resume-web:${var.image_tag}"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "API_URL"
        value = "https://${azurerm_container_app.api.ingress[0].fqdn}"
      }

      env {
        name        = "APP_KEY"
        secret_name = "laravel-app-key"
      }

      env {
        name        = "APPLICATIONINSIGHTS_CONNECTION_STRING"
        secret_name = "appinsights-connection-string"
      }

      dynamic "env" {
        for_each = local.laravel_env
        content {
          name  = env.key
          value = env.value
        }
      }
    }

    http_scale_rule {
      name                = "http-scale"
      concurrent_requests = "50"
    }
  }

  depends_on = [time_sleep.rbac_propagation]
}

# ---------------- Alerting ----------------

resource "azurerm_monitor_action_group" "email" {
  count               = var.alert_email == "" ? 0 : 1
  name                = "ag-resume-${var.suffix}"
  resource_group_name = local.rg
  short_name          = "resumeag"

  email_receiver {
    name          = "owner"
    email_address = var.alert_email
  }
}

# Availability test: Azure calls the API's health endpoint (/up) every 5 minutes
# from three locations.
resource "azurerm_application_insights_standard_web_test" "api_up" {
  name                    = "webtest-api-up-${var.suffix}"
  resource_group_name     = local.rg
  location                = local.location
  application_insights_id = azurerm_application_insights.ai.id
  geo_locations           = ["emea-nl-ams-azr", "emea-gb-db3-azr", "emea-fr-pra-edge"]
  frequency               = 300
  timeout                 = 30
  enabled                 = true

  request {
    url = "https://${azurerm_container_app.api.ingress[0].fqdn}/up"
  }

  validation_rules {
    expected_status_code = 200
  }
}

# Alert: fires when the API health check fails from 2 or more locations.
resource "azurerm_monitor_metric_alert" "api_down" {
  name                = "alert-api-down-${var.suffix}"
  resource_group_name = local.rg
  scopes              = [azurerm_application_insights_standard_web_test.api_up.id, azurerm_application_insights.ai.id]
  description         = "API health check (/up) failing from 2 or more locations"
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  application_insights_web_test_location_availability_criteria {
    web_test_id           = azurerm_application_insights_standard_web_test.api_up.id
    component_id          = azurerm_application_insights.ai.id
    failed_location_count = 2
  }

  dynamic "action" {
    for_each = azurerm_monitor_action_group.email
    content {
      action_group_id = action.value.id
    }
  }
}
