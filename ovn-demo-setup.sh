# OVN Demo Environment Setup
# This script sets up a complete OVN environment on se-c1-18-cpu (controller) and se-c1-19-cpu (compute)

## Node Configuration
# Controller Node: se-c1-18-cpu (100.113.52.2)
# Compute Node: se-c1-19-cpu (100.77.145.62)

## Step 1: Create OVN Configuration Files

### Controller Node (se-c1-18-cpu) Setup

# 1. Create OVN directories
mkdir -p /home/ubuntu/ovn-demo/{config,logs,data}
cd /home/ubuntu/ovn-demo

# 2. Create OVN Northbound Database configuration
cat > config/ovn-nb-db-server.conf << 'EOF'
[ovn-db]
remote=tcp:0.0.0.0:6641
EOF

# 3. Create OVN Southbound Database configuration  
cat > config/ovn-sb-db-server.conf << 'EOF'
[ovn-db]
remote=tcp:0.0.0.0:6642
EOF

# 4. Create OVN Northd configuration
cat > config/ovn-northd.conf << 'EOF'
[ovn-northd]
north-db=tcp:127.0.0.1:6641
south-db=tcp:127.0.0.1:6642
EOF

# 5. Create Neutron configuration for OVN
cat > config/neutron.conf << 'EOF'
[DEFAULT]
core_plugin = ml2
service_plugins = ovn-router,segments,port_forwarding,firewall_v2,network_segment_range
transport_url = rabbit://openstack:password@localhost:5672/
auth_strategy = noauth
state_path = /var/lib/neutron
interface_driver = openvswitch
dhcp_agents_per_network = 1
l3_ha = False
allow_overlapping_ips = True
router_distributed = True
max_l3_agents_per_router = 0
min_l3_agents_per_router = 0
l3_ha_net_cidr = 169.254.192.0/18
max_fixed_ips_per_port = 5
notification_driver = neutron.openstack.common.notifier.rpc_notifier
notification_driver = neutron.openstack.common.notifier.no_op_notifier
rpc_workers = 1
api_workers = 1
rpc_state_report_workers = 1
agent_down_time = 75
report_interval = 4
service_plugins = ovn-router,segments,port_forwarding,firewall_v2,network_segment_range
dhcp_agents_per_network = 1
allow_overlapping_ips = True
router_distributed = True
max_l3_agents_per_router = 0
min_l3_agents_per_router = 0
l3_ha_net_cidr = 169.254.192.0/18
max_fixed_ips_per_port = 5
notification_driver = neutron.openstack.common.notifier.rpc_notifier
notification_driver = neutron.openstack.common.notifier.no_op_notifier
rpc_workers = 1
api_workers = 1
rpc_state_report_workers = 1
agent_down_time = 75
report_interval = 4
EOF

# 6. Create ML2 configuration for OVN
cat > config/ml2_conf.ini << 'EOF'
[ml2]
type_drivers = flat,vlan,vxlan,geneve
tenant_network_types = vlan,vxlan,geneve
mechanism_drivers = ovn
extension_drivers = port_security,qos

[ml2_type_flat]
flat_networks = *

[ml2_type_vlan]
network_vlan_ranges = physnet1:100:200

[ml2_type_vxlan]
vni_ranges = 1000:2000

[ml2_type_geneve]
vni_ranges = 2000:3000

[ovn]
ovn_nb_connection = tcp:127.0.0.1:6641
ovn_sb_connection = tcp:127.0.0.1:6642
ovn_l3_mode = true
ovn_metadata_enabled = true
ovn_native_dhcp = true
EOF

### Compute Node (se-c1-19-cpu) Setup

# 1. Create OVN Controller configuration
cat > config/ovn-controller.conf << 'EOF'
[ovn-controller]
ovn-remote=tcp:100.113.52.2:6642
ovn-encap-type=geneve
ovn-encap-ip=100.77.145.62
EOF


