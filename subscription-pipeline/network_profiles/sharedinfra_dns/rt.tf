resource "azurerm_route_table" "rts" {
    name                 = "test-rt"
    location             = var.region
    resource_group_name  = var.resource_group_name

    route {
        name             = "test"
        address_prefix   = "0.0.0.0/0"
        next_hop_type    = "VirtualAppliance"
        next_hop_in_ip_address = var.firewall.next_hop_ip
    }

    tags = var.tags
}