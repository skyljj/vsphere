# VM Reimage Ansible Role

This Ansible role automates the VM OS reimage process in vSphere environment.

## Overview

The role performs the following workflow:
1. **Pre-check**: Validates required inputs (VM name, target OS version, etc.)
2. **Add PXE Adapter**: Adds a new network adapter to the VM with PXE VLAN assignment
3. **Configure Boot Order**: Configures VM to boot from PXE NIC instead of OS disk
4. **Infoblox Integration**: Adds the MAC address to Infoblox DHCP filter based on OS version
5. **Reboot**: Powers on the VM to start PXE boot process
6. **Tower Job 1**: Triggers first Ansible Tower job to configure the system (optional)
7. **Monitor Job 1**: Monitors the first Tower job until completion
8. **Tower Job 2**: Triggers second Ansible Tower job after first job completes (optional)

## Requirements

- Ansible >= 2.9
- Python >= 3.6
- Ansible collections:
  - `community.vmware`
- Access to vCenter Server
- Access to Infoblox API

## Role Variables

### Required Variables

- `vm_name`: Name of the VM to reimage
- `target_os_version`: Target OS version (e.g., "rhel-8", "ubuntu-20.04")
- `vcenter_hostname`: vCenter Server hostname/IP
- `vcenter_username`: vCenter username
- `vcenter_password`: vCenter password
- `pxe_network_name`: Name of the PXE network/VLAN in vSphere

### Optional Variables

- `validate_certs`: Validate SSL certificates (default: false)
- `pxe_adapter_type`: Network adapter type (default: "vmxnet3")
- `pxe_mac_address`: Specific MAC address for PXE adapter (optional, auto-generated if not provided)
- `infoblox_hostname`: Infoblox server hostname/IP
- `infoblox_username`: Infoblox username
- `infoblox_password`: Infoblox password
- `infoblox_validate_certs`: Validate Infoblox SSL certificates (default: false)
- `tower_hostname`: Ansible Tower hostname/IP (optional)
- `tower_username`: Tower username (required if Tower is enabled)
- `tower_password`: Tower password (required if Tower is enabled)
- `tower_validate_certs`: Validate Tower SSL certificates (default: false)
- `tower_job_template_id_1`: First Tower job template ID for system configuration (required if Tower is enabled)
- `tower_job_template_id_2`: Second Tower job template ID for post-configuration (optional)
- `tower_job_extra_vars_1`: Extra variables for first Tower job (default: {})
- `tower_job_extra_vars_2`: Extra variables for second Tower job (default: {})
- `tower_job_max_retries`: Maximum retries for job status polling (default: 360 = 1 hour with 10s interval)
- `tower_job_poll_interval`: Polling interval in seconds (default: 10)

## Usage

### Basic Example

```yaml
---
- hosts: localhost
  gather_facts: false
  roles:
    - vm_reimage
  vars:
    vm_name: "test-vm-01"
    target_os_version: "rhel-8"
    vcenter_hostname: "vcenter.example.com"
    vcenter_username: "administrator@vsphere.local"
    vcenter_password: "password"
    pxe_network_name: "PXE-VLAN"
    infoblox_hostname: "infoblox.example.com"
    infoblox_username: "admin"
    infoblox_password: "password"
```

### Advanced Example with Custom Settings

```yaml
---
- hosts: localhost
  gather_facts: false
  roles:
    - vm_reimage
  vars:
    vm_name: "prod-vm-01"
    target_os_version: "ubuntu-22.04"
    vcenter_hostname: "vcenter.example.com"
    vcenter_username: "administrator@vsphere.local"
    vcenter_password: "{{ vault_vcenter_password }}"
    validate_certs: true
    pxe_network_name: "PXE-Network"
    pxe_adapter_type: "vmxnet3"
    pxe_mac_address: "00:50:56:00:00:01"
    infoblox_hostname: "infoblox.example.com"
    infoblox_username: "admin"
    infoblox_password: "{{ vault_infoblox_password }}"
    infoblox_validate_certs: true
    tower_hostname: "tower.example.com"
    tower_username: "admin"
    tower_password: "{{ vault_tower_password }}"
    tower_job_template_id_1: "123"
    tower_job_template_id_2: "456"
    tower_job_extra_vars_1:
      custom_var: "value1"
    tower_job_extra_vars_2:
      custom_var: "value2"
```

### Example with Tower Jobs Only

```yaml
---
- hosts: localhost
  gather_facts: false
  roles:
    - vm_reimage
  vars:
    vm_name: "test-vm-01"
    target_os_version: "rhel-8"
    vcenter_hostname: "vcenter.example.com"
    vcenter_username: "administrator@vsphere.local"
    vcenter_password: "password"
    pxe_vlan_name: "PXE-VLAN"
    infoblox_hostname: "infoblox.example.com"
    infoblox_username: "admin"
    infoblox_password: "password"
    # Tower configuration
    tower_hostname: "tower.example.com"
    tower_username: "admin"
    tower_password: "password"
    tower_job_template_id_1: "123"  # System configuration job
    tower_job_template_id_2: "456"  # Post-configuration job (optional)
```

## OS Version Mapping

The role includes default mappings for common OS versions to Infoblox DHCP filter names:

- `rhel-8` → `rhel8-pxe-filter`
- `rhel-9` → `rhel9-pxe-filter`
- `ubuntu-20.04` → `ubuntu2004-pxe-filter`
- `ubuntu-22.04` → `ubuntu2204-pxe-filter`
- `windows-2022` → `windows2022-pxe-filter`
- `windows-2019` → `windows2019-pxe-filter`

You can override these mappings by setting `os_version_mapping` variable.

## Tower Job Workflow

When Tower is configured, the role will:

1. **Trigger First Job**: Launches the first Tower job template (system configuration)
2. **Monitor Job Status**: Polls the job status every 10 seconds (configurable) until completion
3. **Check Job Result**: Validates that the first job completed successfully
4. **Trigger Second Job**: If configured, launches the second Tower job template (post-configuration)
5. **Monitor Second Job**: Polls the second job status until completion
6. **Fail on Error**: If any Tower job fails, the role will fail with detailed error messages

### Tower Job Variables

The role automatically passes the following variables to Tower jobs:
- `vm_name`: VM name
- `target_os_version`: Target OS version
- `first_job_id`: First Tower job ID (only passed to second job)

You can add additional variables using `tower_job_extra_vars_1` and `tower_job_extra_vars_2`.

## Error Handling

The role includes comprehensive error handling:
- Input validation in `precheck.yml`
- VM existence checks
- Network adapter existence checks
- Infoblox API error handling
- Tower authentication and job launch error handling
- Tower job status monitoring with timeout
- Detailed error messages for troubleshooting

## Logging

The role provides detailed logging at each step:
- Pre-check completion
- Network adapter addition with MAC address
- Boot configuration changes
- Infoblox MAC address registration
- VM reboot initiation
- Tower job launch and completion status
- Tower job monitoring progress

## Dependencies

None

## License

Proprietary

## Author Information

VM Automation Team
