#!/bin/bash
set -e

AWS_REGION="ap-south-1"
AWS_ACCOUNT_ID="<your_aws_account_id>"
REPO_URI="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/aws-cicd-demo"

aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REPO_URI

docker pull $REPO_URI:dev
docker run -d --name app-dev -p 3000:3000 --restart unless-stopped $REPO_URI:dev
