output "vnet_name" {
    value = azurerm_virtual_network.vnets.name
}

output "vnet_id" {
    value = azurerm_virtual_network.vnets.id
}

output "subnet_ids" {
    value = length(azurerm_template_deployment.subnets) > 0 ? [ for subnet in var.subnets : lookup(azurerm_template_deployment.subnets[0].outputs, subnet.name, "")] : []
}

