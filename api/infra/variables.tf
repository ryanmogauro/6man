variable "aws_region" {
  description = "Region for every resource in this stack. The ACM certificate must live here too, since it terminates on an ALB rather than CloudFront."
  type        = string
  default     = "us-east-1"
}

variable "api_hostname" {
  description = "Public hostname for the API, e.g. api.example.com. The certificate is issued for exactly this name."
  type        = string
}

variable "route53_zone_id" {
  description = "Hosted zone for api_hostname, if its DNS is in Route 53. Set it and Terraform creates both the certificate-validation record and the alias record. Leave it empty and the records are printed as outputs for you to add at your registrar instead."
  type        = string
  default     = ""
}

variable "github_repository" {
  description = <<-DESC
    The repository part of the GitHub OIDC subject allowed to deploy. Only a push
    to github_branch of this repository can assume the deploy role.

    Repositories created after 2026-07-15 send numeric IDs in the subject, so the
    value is "owner@OWNER_ID/name@REPO_ID". Older ones send "owner/name". See
    README.md, step 2, for how to look the IDs up.
  DESC
  type        = string
}

variable "github_branch" {
  description = "The only branch whose workflow runs may assume the deploy role."
  type        = string
  default     = "main"
}

variable "create_github_oidc_provider" {
  description = "Create the account's GitHub OIDC provider. Set to false if the account already has one — there can only be one per issuer, and a second create fails with EntityAlreadyExists."
  type        = bool
  default     = true
}

variable "vpc_id" {
  description = "VPC for the load balancer and tasks. Empty means look up the account's default VPC."
  type        = string
  default     = ""
}

variable "subnet_ids" {
  description = "Subnets for the load balancer and tasks. Empty means every subnet in the default VPC. Worth setting explicitly if you hit a capacity error: us-east-1e has historically been short on Fargate capacity."
  type        = list(string)
  default     = []
}

variable "task_cpu" {
  description = "Fargate CPU units. 512 = 0.5 vCPU, about $15/month before memory."
  type        = number
  default     = 512
}

variable "task_memory" {
  description = "Fargate memory in MiB. Must be a legal pairing with task_cpu."
  type        = number
  default     = 1024
}

variable "desired_count" {
  description = <<-DESC
    Number of tasks. Keep this at 1.

    cmd/server/main.go starts a Hub holding live game state in memory, a game
    poller on a 3s tick and an odds poller on 20s. A second task is a second
    poller against BallDontLie and a second writer racing on the same rows,
    which is the failure that commit 9975164 ("stop a stale live line score
    overwriting the finished one") fixed inside one process. Step Functions is
    already safe — trigger_step_func.go names executions finalize-game-<id>, so
    a duplicate trigger is rejected — but nothing else is.

    Redundancy for the HTTP API means splitting the stateless handlers out of
    this binary and leaving only /ws/* on a single task. See README.md.
  DESC
  type        = number
  default     = 1

  validation {
    condition     = var.desired_count == 1
    error_message = "The live hub is a singleton; see the comment above before raising this."
  }
}

variable "alb_idle_timeout" {
  description = <<-DESC
    Seconds an idle connection is held open. Not the default 60: internal/live/client.go
    pings WebSocket clients every 54s against a 60s pongWait, which leaves only
    six seconds of margin against a 60s idle timeout. 300 keeps the live
    connections up without relying on that margin.
  DESC
  type        = number
  default     = 300
}

variable "image_tag" {
  description = "Tag for the task definition's image. Only the first revision uses it — the deploy workflow registers later revisions with the commit SHA, and the service ignores Terraform's task_definition after creation."
  type        = string
  default     = "bootstrap"
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention. gin.Default() logs every request, so this is the main lever on log cost."
  type        = number
  default     = 14
}

variable "mappings_bucket" {
  description = "Bucket holding the three ID mapping files, loaded at startup by internal/live/mappings.go."
  type        = string
  default     = "bird-app-configs"
}

variable "step_function_name" {
  description = "State machine the hub starts when a game goes Final."
  type        = string
  default     = "finalize-game-workflow"
}

variable "reddit_user_agent" {
  description = "Sent to Reddit's API. Reddit rejects requests with a generic or empty user agent."
  type        = string
  default     = "bird-api/1.0"
}

variable "enable_deletion_protection" {
  description = "Guards the load balancer against an accidental destroy. Set false before tearing the stack down."
  type        = bool
  default     = true
}
