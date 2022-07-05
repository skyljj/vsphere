output "rt_id" {
    value = azurerm_route_table.rts.id
}

output "rt_name" {
    value = azurerm_route_table.rts.name
}

output "nsg_id" {
    value = azurerm_network_security_group.nsg.id
}

output "nsg_name" {
    value = azurerm_network_security_group.nsg.name
}