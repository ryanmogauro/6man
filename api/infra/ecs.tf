resource "aws_cloudwatch_log_group" "api" {
  name              = "/ecs/${local.name}"
  retention_in_days = var.log_retention_days
}

resource "aws_ecs_cluster" "main" {
  name = local.cluster

  setting {
    # Container Insights bills per metric and this stack runs one task; the ALB
    # target-group metrics and the log group cover what it would tell us.
    name  = "containerInsights"
    value = "disabled"
  }
}

resource "aws_ecs_task_definition" "api" {
  family                   = local.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "api"
      image     = "${aws_ecr_repository.api.repository_url}:${var.image_tag}"
      essential = true

      portMappings = [{
        containerPort = 8080
        protocol      = "tcp"
      }]

      # No container healthCheck: the runtime image is distroless and has no
      # shell or curl to run one with. The ALB target group polls /healthz
      # instead, and the service will not consider a task healthy without it.

      environment = [
        { name = "PORT", value = "8080" },
        # gin.Default() otherwise starts in debug mode and says so on every line.
        { name = "GIN_MODE", value = "release" },
        { name = "MAPPINGS_BUCKET", value = var.mappings_bucket },
        { name = "STEP_FUNCTION_ARN", value = local.step_function_arn },
        { name = "REDDIT_USER_AGENT", value = var.reddit_user_agent },
      ]

      secrets = [
        for name in local.secret_names : {
          name      = name
          valueFrom = "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${local.ssm_prefix}/${name}"
        }
      ]

      # Long enough for the 20s drain in main.go to finish before SIGKILL.
      stopTimeout = 30

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.api.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "api"
        }
      }
    }
  ])
}

resource "aws_ecs_service" "api" {
  name            = local.name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.api.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = local.subnet_ids
    security_groups  = [aws_security_group.task.id]
    assign_public_ip = true # for egress; ingress is closed to all but the ALB
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.api.arn
    container_name   = "api"
    container_port   = 8080
  }

  # Startup is not instant: LoadMappingsFromS3 blocks, then the hub seeds the
  # day's games from the database before the first request is served.
  health_check_grace_period_seconds = 60

  # 100/200 starts the replacement and waits for it to pass health checks before
  # stopping the old task, so no request is refused. The cost is roughly a
  # minute with two pollers running: the database writes are idempotent upserts
  # and duplicate finalize triggers are rejected by name, so the overlap is
  # safe. The alternative, 0/100, trades that for a hard outage on every deploy.
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  # A task that crash-loops rolls back to the last working definition instead of
  # leaving the service down.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  lifecycle {
    # The deploy workflow registers a new task definition per commit and points
    # the service at it. Without this, the next `terraform apply` would quietly
    # roll production back to whatever revision Terraform last created.
    ignore_changes = [task_definition, desired_count]
  }

  # A target group has to be attached to a listener before a service may use it.
  depends_on = [aws_lb_listener.https]
}
