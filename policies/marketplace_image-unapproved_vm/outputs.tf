output "policy_id" {
    value = azurerm_policy_definition.deny_unapproved_marketplace_image.id
}

output "policy_assignment_id" {
    value = azurerm_subscription_policy_assignment.deny_unapproved_img.id
}