#!/bin/bash

# Subnet Creation Script for Coruscant AWS Lab
# This script automates the creation of subnets within predefined VPCs in AWS.
# It reads a configuration array of subnet details, checks for existing subnets to avoid duplicates,
# and creates new subnets with appropriate tags if they don't exist.
# Prerequisites: AWS CLI configured with necessary permissions, VPCs already created via VPC_Create.sh.

# Verify by running 
# aws ec2 describe-subnets --query 'Subnets[*].{Name:Tags[?Key==`Name`].Value | [0], CIDR:CidrBlock, VPC:VpcId}' --output table --output table


# --- Imperial Subnet Configuration ---
# This array defines the subnets to be created.
# Format: "VPC_NAME:SUBNET_NAME:CIDR:AZ_SUFFIX"
# - VPC_NAME: The name tag of the VPC where the subnet will be created.
# - SUBNET_NAME: The name tag for the new subnet.
# - CIDR: The CIDR block for the subnet (e.g., 10.0.1.0/24).
# - AZ_SUFFIX: The availability zone suffix (e.g., 'a' for ap-south-2a).
# Note: AZ_SUFFIX 'a' maps to ap-south-2a in the specified region.
SUB_CONFIG=(
  "The-Bridge:Bridge-Public:10.0.1.0/24:a"
  "The-Bridge:Bridge-Private:10.0.2.0/24:a"
  "The-Training-Grounds:Training-Private:10.1.1.0/24:a"
  "The-Outer-Rim:OuterRim-Private:10.2.1.0/24:a"
  "The-Arsenal:Arsenal-Private:10.3.1.0/24:a"
  "The-Vault:Vault-Private:10.254.1.0/24:a"
  "The-Sanitizer:Sanitizer-Private:10.255.1.0/24:a"
)

# Define the AWS region where the subnets will be created.
# This should match the region used for VPC creation.
REGION="ap-south-2"

# Print a header message to indicate the start of the subnet creation process.
echo "----------------------------------------------------"
echo "Beginning Subnet Manifest for the Imperial Fleet..."
echo "----------------------------------------------------"

# Loop through each entry in the SUB_CONFIG array to process subnet creation.
for ENTRY in "${SUB_CONFIG[@]}"; do
    # Parse the ENTRY string into variables using ':' as the delimiter.
    # This splits the string into VPC_NAME, SUB_NAME, CIDR, and AZ_SUF.
    IFS=':' read -r VPC_NAME SUB_NAME CIDR AZ_SUF <<< "$ENTRY"
    
    # Step 1: Locate the VPC ID by searching for the VPC with the matching Name tag.
    # Use AWS CLI to describe VPCs filtered by the tag Name=$VPC_NAME.
    # Query the first VPC's ID and output as text.
    VPC_ID=$(aws ec2 describe-vpcs \
        --filters "Name=tag:Name,Values=$VPC_NAME" \
        --query 'Vpcs[0].VpcId' --output text)

    # Check if the VPC_ID is "None" or empty, indicating the VPC was not found.
    # This could happen if the VPC hasn't been created yet or due to permissions/quota issues.
    if [ "$VPC_ID" == "None" ] || [ -z "$VPC_ID" ]; then
        echo "[SKIP] Sector $VPC_NAME not found (Quota pending?)"
        continue  # Skip to the next entry in the loop.
    fi

    # Step 2: Check if a subnet with the same CIDR already exists in the VPC to avoid duplication.
    # Query subnets in the VPC with the matching CIDR block.
    EXISTING_SUB=$(aws ec2 describe-subnets \
        --filters "Name=vpc-id,Values=$VPC_ID" "Name=cidr-block,Values=$CIDR" \
        --query 'Subnets[0].SubnetId' --output text)

    # If an existing subnet is found (not "None"), inform the user it's already there.
    if [ "$EXISTING_SUB" != "None" ]; then
        echo "[OK]   Subnet $SUB_NAME already exists ($EXISTING_SUB)"
    else
        # If no existing subnet, proceed to create a new one.
        echo "[NEW]  Carving $SUB_NAME in $VPC_NAME ($CIDR)..."
        
        # Step 3: Create the Subnet using AWS CLI.
        # Specify the VPC ID, CIDR block, and availability zone.
        # Query and capture the new Subnet ID.
        SUB_ID=$(aws ec2 create-subnet \
            --vpc-id "$VPC_ID" \
            --cidr-block "$CIDR" \
            --availability-zone "${REGION}${AZ_SUF}" \
            --query 'Subnet.SubnetId' --output text)

        # Step 4: Tag the newly created subnet with its name for easy identification.
        aws ec2 create-tags --resources "$SUB_ID" --tags "Key=Name,Value=$SUB_NAME"
        # Confirm the creation with the subnet ID.
        echo "       Done! Manifested: $SUB_ID"
    fi
done

# Print a footer message indicating the process is complete.
echo "----------------------------------------------------"
echo "Subnetting Phase Complete."