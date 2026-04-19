# VPC Creation Script for Coruscant AWS Lab
# This script creates multiple VPCs in AWS using predefined CIDR blocks.
# Each VPC is named after a sector and tagged accordingly.

# Define the 5 currently available sectors
declare -A VPCS=(
  ["The-Bridge"]="10.0.0.0/16"
  ["The-Training-Grounds"]="10.1.0.0/16"
  ["The-Outer-Rim"]="10.2.0.0/16"
  ["The-Arsenal"]="10.3.0.0/16"
  ["The-Vault"]="10.254.0.0/16"
)

# Loop through each VPC sector and create it in AWS
for NAME in "${!VPCS[@]}"; do
  CIDR=${VPCS[$NAME]}
  # Print a message indicating the VPC creation is starting
  echo "Manifesting $NAME ($CIDR)..."
  # Create the VPC using AWS CLI and capture the VPC ID
  V_ID=$(aws ec2 create-vpc --cidr-block $CIDR --query 'Vpc.VpcId' --output text)
  # Tag the VPC with its name
  aws ec2 create-tags --resources $V_ID --tags Key=Name,Value=$NAME
  # Confirm creation with the VPC ID
  echo "Confirmed: $NAME is online with ID: $V_ID"
done