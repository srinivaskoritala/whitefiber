#!/bin/bash

# AI HPC Cluster VM Creation Script
# Creates VMs using both OpenStack CLI and REST APIs
# Runs on controller node: ubuntu@se-c1-18-cpu (100.113.52.2)

set -e

# Configuration
CONTROLLER_IP="100.113.52.2"
CONTROLLER_USER="ubuntu"
ADMIN_USER="admin"
ADMIN_PASSWORD="password"
PROJECT_NAME="ai-hpc-cluster"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}"
    exit 1
}

warning() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

info() {
    echo -e "${BLUE}[INFO] $1${NC}"
}

# Create VM using OpenStack CLI
create_vm_cli() {
    local vm_name=$1
    local flavor=$2
    local image=$3
    local network=$4
    
    log "Creating VM '$vm_name' using OpenStack CLI..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Create VM
        openstack server create \\
            --flavor $flavor \\
            --image $image \\
            --network $network \\
            --security-group hpc-sg \\
            --key-name ai-hpc-keypair \\
            --name $vm_name \\
            --wait \\
            $vm_name
        
        # Get VM details
        echo "VM Details:"
        openstack server show $vm_name --format table
        
        # Get VM IP
        VM_IP=\$(openstack server show $vm_name -c addresses -f value | grep -o '[0-9.]*' | head -1)
        echo "VM IP Address: \$VM_IP"
EOF
    
    log "VM '$vm_name' created successfully via CLI."
}

# Create VM using REST API
create_vm_rest() {
    local vm_name=$1
    local flavor=$2
    local image=$3
    local network=$4
    
    log "Creating VM '$vm_name' using REST API..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token
        TOKEN=\$(openstack token issue -f value -c id)
        
        # Get project ID
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        # Get flavor ID
        FLAVOR_ID=\$(openstack flavor show $flavor -f value -c id)
        
        # Get image ID
        IMAGE_ID=\$(openstack image show $image -f value -c id)
        
        # Get network ID
        NETWORK_ID=\$(openstack network show $network -f value -c id)
        
        # Get security group ID
        SG_ID=\$(openstack security group show hpc-sg -f value -c id)
        
        # Get keypair name
        KEYPAIR_NAME="ai-hpc-keypair"
        
        # Create VM using REST API
        curl -X POST \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            -d '{
                "server": {
                    "name": "$vm_name",
                    "imageRef": "'\$IMAGE_ID'",
                    "flavorRef": "'\$FLAVOR_ID'",
                    "networks": [{"uuid": "'\$NETWORK_ID'"}],
                    "security_groups": [{"name": "hpc-sg"}],
                    "key_name": "'\$KEYPAIR_NAME'"
                }
            }' \\
            http://$CONTROLLER_IP:8774/v2.1/\$PROJECT_ID/servers
        
        echo "VM '$vm_name' created successfully via REST API"
EOF
    
    log "VM '$vm_name' created successfully via REST API."
}

# Create multiple VMs for testing
create_test_vms() {
    log "Creating test VMs for validation..."
    
    # Create HPC VMs via CLI
    create_vm_cli "hpc-cli-1" "hpc-small" "ubuntu-22.04" "internal"
    create_vm_cli "hpc-cli-2" "hpc-medium" "ubuntu-22.04" "internal"
    create_vm_cli "hpc-cli-3" "hpc-large" "ubuntu-22.04" "internal"
    
    # Create GPU VMs via CLI
    create_vm_cli "gpu-cli-1" "gpu-small" "ubuntu-22.04" "internal"
    create_vm_cli "gpu-cli-2" "gpu-medium" "ubuntu-22.04" "internal"
    
    # Create VMs via REST API
    create_vm_rest "hpc-rest-1" "hpc-small" "ubuntu-22.04" "internal"
    create_vm_rest "hpc-rest-2" "hpc-medium" "ubuntu-22.04" "internal"
    create_vm_rest "gpu-rest-1" "gpu-small" "ubuntu-22.04" "internal"
    
    log "Test VMs created successfully."
}

# Validate VM creation
validate_vms() {
    log "Validating VM creation..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        echo "=== VM Validation Report ==="
        echo ""
        echo "📊 Total VMs Created:"
        openstack server list --format table
        
        echo ""
        echo "📈 Resource Usage:"
        openstack usage show --start 2025-01-01 --end 2025-12-31
        
        echo ""
        echo "🌐 Network Status:"
        openstack network list --format table
        
        echo ""
        echo "🔐 Security Groups:"
        openstack security group list --format table
        
        echo ""
        echo "💾 Flavors:"
        openstack flavor list --format table
        
        echo ""
        echo "🖼️ Images:"
        openstack image list --format table
        
        echo ""
        echo "🔑 Keypairs:"
        openstack keypair list --format table
        
        echo ""
        echo "=== Validation Complete ==="
EOF
    
    log "VM validation completed."
}

# Test VM connectivity
test_vm_connectivity() {
    log "Testing VM connectivity..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        echo "=== VM Connectivity Test ==="
        echo ""
        
        # Get list of VMs
        VMS=\$(openstack server list -f value -c Name -c Status)
        
        while IFS= read -r line; do
            if [ -n "\$line" ]; then
                VM_NAME=\$(echo \$line | awk '{print \$1}')
                VM_STATUS=\$(echo \$line | awk '{print \$2}')
                
                echo "Testing VM: \$VM_NAME (Status: \$VM_STATUS)"
                
                if [ "\$VM_STATUS" = "ACTIVE" ]; then
                    # Get VM IP
                    VM_IP=\$(openstack server show \$VM_NAME -c addresses -f value | grep -o '[0-9.]*' | head -1)
                    
                    if [ -n "\$VM_IP" ]; then
                        echo "  IP Address: \$VM_IP"
                        
                        # Test ping
                        if ping -c 1 \$VM_IP > /dev/null 2>&1; then
                            echo "  ✅ Ping successful"
                        else
                            echo "  ❌ Ping failed"
                        fi
                    else
                        echo "  ❌ No IP address assigned"
                    fi
                else
                    echo "  ⚠️ VM not active"
                fi
                echo ""
            fi
        done <<< "\$VMS"
        
        echo "=== Connectivity Test Complete ==="
EOF
    
    log "VM connectivity test completed."
}

# Create floating IPs and assign them
assign_floating_ips() {
    log "Creating and assigning floating IPs..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        echo "=== Floating IP Assignment ==="
        echo ""
        
        # Get list of active VMs
        VMS=\$(openstack server list --status ACTIVE -f value -c Name -c ID)
        
        while IFS= read -r line; do
            if [ -n "\$line" ]; then
                VM_NAME=\$(echo \$line | awk '{print \$1}')
                VM_ID=\$(echo \$line | awk '{print \$2}')
                
                echo "Assigning floating IP to: \$VM_NAME"
                
                # Allocate floating IP
                FLOATING_IP=\$(openstack floating ip create external --format value -c floating_ip_address)
                
                # Associate floating IP
                openstack server add floating ip \$VM_ID \$FLOATING_IP
                
                echo "  ✅ Floating IP \$FLOATING_IP assigned to \$VM_NAME"
            fi
        done <<< "\$VMS"
        
        echo ""
        echo "=== Floating IP Assignment Complete ==="
EOF
    
    log "Floating IP assignment completed."
}

# Display final status
display_final_status() {
    log "Displaying final cluster status..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        echo ""
        echo "=========================================="
        echo "AI HPC Cluster Final Status"
        echo "=========================================="
        echo ""
        echo "🌐 Horizon Dashboard: http://$CONTROLLER_IP"
        echo "👤 Username: $ADMIN_USER"
        echo "🔑 Password: $ADMIN_PASSWORD"
        echo "📁 Project: $PROJECT_NAME"
        echo ""
        echo "🖥️ Active VMs:"
        openstack server list --status ACTIVE --format table
        echo ""
        echo "📊 Resource Usage:"
        openstack usage show --start 2025-01-01 --end 2025-12-31
        echo ""
        echo "🌐 Networks:"
        openstack network list --format table
        echo ""
        echo "🔐 Security Groups:"
        openstack security group list --format table
        echo ""
        echo "💾 Flavors:"
        openstack flavor list --format table
        echo ""
        echo "🖼️ Images:"
        openstack image list --format table
        echo ""
        echo "=========================================="
EOF
    
    log "Final status display completed."
}

# Main menu
show_menu() {
    echo ""
    echo "=========================================="
    echo "AI HPC Cluster VM Management"
    echo "=========================================="
    echo ""
    echo "1. Create VM via OpenStack CLI"
    echo "2. Create VM via REST API"
    echo "3. Create test VMs (both methods)"
    echo "4. Validate VM creation"
    echo "5. Test VM connectivity"
    echo "6. Assign floating IPs"
    echo "7. Display final status"
    echo "8. Exit"
    echo ""
    echo "=========================================="
}

# Main execution
main() {
    log "AI HPC Cluster VM Management"
    
    while true; do
        show_menu
        read -p "Select an option (1-8): " choice
        
        case $choice in
            1)
                read -p "Enter VM name: " vm_name
                read -p "Enter flavor (hpc-small, hpc-medium, hpc-large, gpu-small, gpu-medium, gpu-large): " flavor
                read -p "Enter image (ubuntu-22.04): " image
                read -p "Enter network (internal): " network
                create_vm_cli $vm_name $flavor $image $network
                ;;
            2)
                read -p "Enter VM name: " vm_name
                read -p "Enter flavor (hpc-small, hpc-medium, hpc-large, gpu-small, gpu-medium, gpu-large): " flavor
                read -p "Enter image (ubuntu-22.04): " image
                read -p "Enter network (internal): " network
                create_vm_rest $vm_name $flavor $image $network
                ;;
            3)
                create_test_vms
                ;;
            4)
                validate_vms
                ;;
            5)
                test_vm_connectivity
                ;;
            6)
                assign_floating_ips
                ;;
            7)
                display_final_status
                ;;
            8)
                log "Exiting..."
                exit 0
                ;;
            *)
                error "Invalid option. Please select 1-8."
                ;;
        esac
        
        echo ""
        read -p "Press Enter to continue..."
    done
}

# Run main function
main "$@"





