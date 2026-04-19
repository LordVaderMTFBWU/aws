# 1. Delete Subnets first (Dependencies)
echo "Terminating Subnets..."
for SUB_ID in $(aws ec2 describe-subnets --query 'Subnets[?Tags[?Key==`Name` && contains(Value, `The-` || contains(Value, `Bridge`))]].SubnetId' --output text); do
    aws ec2 delete-subnet --subnet-id $SUB_ID
    echo "Subnet $SUB_ID neutralized."
done

# 2. Delete VPCs
echo "Collapsing VPC Sectors..."
for VPC_ID in $(aws ec2 describe-vpcs --query 'Vpcs[?Tags[?Key==`Name` && contains(Value, `The-` || contains(Value, `Bridge`))]].VpcId' --output text); do
    aws ec2 delete-vpc --vpc-id $VPC_ID
    echo "VPC $VPC_ID dissolved into the Force."
done