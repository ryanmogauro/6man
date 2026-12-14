locals {
  name       = "bird-api"
  cluster    = "bird"
  account_id = data.aws_caller_identity.current.account_id
  subnet_ids = length(var.subnet_ids) > 0 ? var.subnet_ids : data.aws_subnets.default.ids
  vpc_id     = var.vpc_id != "" ? var.vpc_id : data.aws_vpc.default[0].id

  step_function_arn = "arn:aws:states:${var.aws_region}:${local.account_id}:stateMachine:${var.step_function_name}"

  # Secrets are referenced by ARN and never read by Terraform. A
  # data.aws_ssm_parameter lookup would copy the values into the state file; the
  # task definition only needs the ARN, and ECS resolves it at launch.
  #
  # Create these with `aws ssm put-parameter` before the second apply — README
  # step 4. SUPABASE_URL is a project endpoint rather than a credential, but it
  # travels with the others so that nothing Supabase-related has to be typed
  # into a tfvars file.
  secret_names = [
    # Shared secret for the two write endpoints. handlers.RequireWriteKey fails
    # closed, so a task launched without this one serves reads and rejects
    # writes rather than leaving them open.
    "API_WRITE_KEY",
    "BDL_API_KEY",
    "SUPABASE_STRING",
    "SUPABASE_KEY",
    "SUPABASE_URL",
    "REDDIT_CLIENT_ID",
    "REDDIT_CLIENT_SECRET",
  ]

  ssm_prefix  = "/bird-api"
  ssm_pattern = "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${local.ssm_prefix}/*"
}

# Skipped entirely when vpc_id is given. Worth knowing that reading it needs
# ec2:DescribeVpcAttribute as well as ec2:DescribeVpcs, which is more than a
# narrowly scoped deploy user tends to have.
data "aws_vpc" "default" {
  count   = var.vpc_id == "" ? 1 : 0
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [local.vpc_id]
  }
}
