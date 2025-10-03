#!/bin/bash

# AI HPC Cluster REST API Testing Script
# Demonstrates OpenStack REST API usage for VM management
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

# Get authentication token
get_auth_token() {
    log "Getting authentication token..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token using OpenStack CLI
        TOKEN=\$(openstack token issue -f value -c id)
        echo "Token: \$TOKEN"
        
        # Get project ID
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        echo "Project ID: \$PROJECT_ID"
        
        # Get user ID
        USER_ID=\$(openstack user show $ADMIN_USER -f value -c id)
        echo "User ID: \$USER_ID"
EOF
    
    log "Authentication token retrieved."
}

# List VMs using REST API
list_vms_rest() {
    log "Listing VMs using REST API..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token and project ID
        TOKEN=\$(openstack token issue -f value -c id)
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        echo "=== VM List via REST API ==="
        echo ""
        
        # List VMs using REST API
        curl -X GET \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            http://$CONTROLLER_IP:8774/v2.1/\$PROJECT_ID/servers | jq '.'
        
        echo ""
        echo "=== VM List Complete ==="
EOF
    
    log "VM list retrieved via REST API."
}

# Create VM using REST API with detailed response
create_vm_rest_detailed() {
    local vm_name=$1
    local flavor=$2
    local image=$3
    local network=$4
    
    log "Creating VM '$vm_name' using REST API with detailed response..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token and project ID
        TOKEN=\$(openstack token issue -f value -c id)
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        # Get flavor ID
        FLAVOR_ID=\$(openstack flavor show $flavor -f value -c id)
        echo "Flavor ID: \$FLAVOR_ID"
        
        # Get image ID
        IMAGE_ID=\$(openstack image show $image -f value -c id)
        echo "Image ID: \$IMAGE_ID"
        
        # Get network ID
        NETWORK_ID=\$(openstack network show $network -f value -c id)
        echo "Network ID: \$NETWORK_ID"
        
        # Get security group ID
        SG_ID=\$(openstack security group show hpc-sg -f value -c id)
        echo "Security Group ID: \$SG_ID"
        
        # Get keypair name
        KEYPAIR_NAME="ai-hpc-keypair"
        
        echo "=== Creating VM '$vm_name' via REST API ==="
        echo ""
        
        # Create VM using REST API
        RESPONSE=\$(curl -X POST \\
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
            http://$CONTROLLER_IP:8774/v2.1/\$PROJECT_ID/servers)
        
        echo "Response: \$RESPONSE"
        
        # Extract VM ID from response
        VM_ID=\$(echo \$RESPONSE | jq -r '.server.id')
        echo "VM ID: \$VM_ID"
        
        # Wait for VM to be created
        echo "Waiting for VM to be created..."
        sleep 30
        
        # Get VM details
        echo "=== VM Details ==="
        curl -X GET \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            http://$CONTROLLER_IP:8774/v2.1/\$PROJECT_ID/servers/\$VM_ID | jq '.'
        
        echo ""
        echo "=== VM Creation Complete ==="
EOF
    
    log "VM '$vm_name' created successfully via REST API."
}

# Get VM details using REST API
get_vm_details_rest() {
    local vm_name=$1
    
    log "Getting VM details for '$vm_name' using REST API..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token and project ID
        TOKEN=\$(openstack token issue -f value -c id)
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        # Get VM ID
        VM_ID=\$(openstack server show $vm_name -f value -c id)
        
        echo "=== VM Details for '$vm_name' via REST API ==="
        echo ""
        
        # Get VM details using REST API
        curl -X GET \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            http://$CONTROLLER_IP:8774/v2.1/\$PROJECT_ID/servers/\$VM_ID | jq '.'
        
        echo ""
        echo "=== VM Details Complete ==="
EOF
    
    log "VM details retrieved for '$vm_name'."
}

# Delete VM using REST API
delete_vm_rest() {
    local vm_name=$1
    
    log "Deleting VM '$vm_name' using REST API..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token and project ID
        TOKEN=\$(openstack token issue -f value -c id)
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        # Get VM ID
        VM_ID=\$(openstack server show $vm_name -f value -c id)
        
        echo "=== Deleting VM '$vm_name' via REST API ==="
        echo ""
        
        # Delete VM using REST API
        curl -X DELETE \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            http://$CONTROLLER_IP:8774/v2.1/\$PROJECT_ID/servers/\$VM_ID
        
        echo "VM '$vm_name' deleted successfully via REST API"
        echo ""
        echo "=== VM Deletion Complete ==="
EOF
    
    log "VM '$vm_name' deleted successfully via REST API."
}

# List flavors using REST API
list_flavors_rest() {
    log "Listing flavors using REST API..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token and project ID
        TOKEN=\$(openstack token issue -f value -c id)
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        echo "=== Flavors List via REST API ==="
        echo ""
        
        # List flavors using REST API
        curl -X GET \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            http://$CONTROLLER_IP:8774/v2.1/\$PROJECT_ID/flavors | jq '.'
        
        echo ""
        echo "=== Flavors List Complete ==="
EOF
    
    log "Flavors list retrieved via REST API."
}

# List images using REST API
list_images_rest() {
    log "Listing images using REST API..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token and project ID
        TOKEN=\$(openstack token issue -f value -c id)
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        echo "=== Images List via REST API ==="
        echo ""
        
        # List images using REST API
        curl -X GET \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            http://$CONTROLLER_IP:9292/v2/images | jq '.'
        
        echo ""
        echo "=== Images List Complete ==="
EOF
    
    log "Images list retrieved via REST API."
}

# List networks using REST API
list_networks_rest() {
    log "Listing networks using REST API..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << EOF
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Get token and project ID
        TOKEN=\$(openstack token issue -f value -c id)
        PROJECT_ID=\$(openstack project show $PROJECT_NAME -f value -c id)
        
        echo "=== Networks List via REST API ==="
        echo ""
        
        # List networks using REST API
        curl -X GET \\
            -H "X-Auth-Token: \$TOKEN" \\
            -H "Content-Type: application/json" \\
            http://$CONTROLLER_IP:9696/v2.0/networks | jq '.'
        
        echo ""
        echo "=== Networks List Complete ==="
EOF
    
    log "Networks list retrieved via REST API."
}

# Comprehensive REST API test
comprehensive_rest_test() {
    log "Running comprehensive REST API test..."
    
    # Get authentication token
    get_auth_token
    
    # List resources
    list_flavors_rest
    list_images_rest
    list_networks_rest
    list_vms_rest
    
    # Create test VM
    create_vm_rest_detailed "rest-test-vm" "hpc-small" "ubuntu-22.04" "internal"
    
    # Get VM details
    get_vm_details_rest "rest-test-vm"
    
    # Delete test VM
    delete_vm_rest "rest-test-vm"
    
    log "Comprehensive REST API test completed."
}

# Main menu
show_menu() {
    echo ""
    echo "=========================================="
    echo "AI HPC Cluster REST API Testing"
    echo "=========================================="
    echo ""
    echo "1. Get authentication token"
    echo "2. List VMs via REST API"
    echo "3. Create VM via REST API"
    echo "4. Get VM details via REST API"
    echo "5. Delete VM via REST API"
    echo "6. List flavors via REST API"
    echo "7. List images via REST API"
    echo "8. List networks via REST API"
    echo "9. Run comprehensive REST API test"
    echo "10. Exit"
    echo ""
    echo "=========================================="
}

# Main execution
main() {
    log "AI HPC Cluster REST API Testing"
    
    while true; do
        show_menu
        read -p "Select an option (1-10): " choice
        
        case $choice in
            1)
                get_auth_token
                ;;
            2)
                list_vms_rest
                ;;
            3)
                read -p "Enter VM name: " vm_name
                read -p "Enter flavor (hpc-small, hpc-medium, hpc-large, gpu-small, gpu-medium, gpu-large): " flavor
                read -p "Enter image (ubuntu-22.04): " image
                read -p "Enter network (internal): " network
                create_vm_rest_detailed $vm_name $flavor $image $network
                ;;
            4)
                read -p "Enter VM name: " vm_name
                get_vm_details_rest $vm_name
                ;;
            5)
                read -p "Enter VM name: " vm_name
                delete_vm_rest $vm_name
                ;;
            6)
                list_flavors_rest
                ;;
            7)
                list_images_rest
                ;;
            8)
                list_networks_rest
                ;;
            9)
                comprehensive_rest_test
                ;;
            10)
                log "Exiting..."
                exit 0
                ;;
            *)
                error "Invalid option. Please select 1-10."
                ;;
        esac
        
        echo ""
        read -p "Press Enter to continue..."
    done
}

# Run main function
main "$@"





