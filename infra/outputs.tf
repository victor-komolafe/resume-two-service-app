output "acr_name" {
  value = azurerm_container_registry.acr.name
}

output "acr_login_server" {
  value = azurerm_container_registry.acr.login_server
}

output "web_url" {
  value = try("https://${azurerm_container_app.web.ingress[0].fqdn}", "")
}

output "api_url" {
  value = try("https://${azurerm_container_app.api.ingress[0].fqdn}", "")
}
