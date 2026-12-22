resource "aws_ecs_cluster" "cluster" {
  name = var.name
  setting {
    name  = "containerInsights"
    value = var.production ? "enabled" : "disabled"
  }
}

resource "aws_ecs_task_definition" "task" {
  for_each                 = var.tags
  family                   = "${var.name}-${each.key}"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = var.execution
  task_role_arn            = var.roles[each.key]
  container_definitions    = jsonencode([{ name = each.key, image = "${var.urls[each.key]}:${each.value}", essential = true, portMappings = [{ containerPort = 8080 }], environment = [for k, v in var.env : { name = k, value = v }], logConfiguration = { logDriver = "awslogs", options = { "awslogs-group" = var.logs, "awslogs-region" = data.aws_region.current.region, "awslogs-stream-prefix" = each.key } } }])
}

resource "aws_ecs_service" "service" {
  for_each                          = var.tags
  name                              = each.key
  cluster                           = aws_ecs_cluster.cluster.id
  task_definition                   = aws_ecs_task_definition.task[each.key].arn
  desired_count                     = var.production ? 2 : 1
  wait_for_steady_state             = true
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 60
  network_configuration {
    subnets         = var.subnets
    security_groups = [var.sg]
  }
  load_balancer {
    target_group_arn = var.targets[each.key]
    container_name   = each.key
    container_port   = 8080
  }
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }
}
