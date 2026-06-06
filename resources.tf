locals {
  # Динамічне створення назв відповідно до ТЗ
  load_balancer_name         = "${var.project_prefix}-lb"
  blue_target_group_name     = "${var.project_prefix}-blue-tg"
  green_target_group_name    = "${var.project_prefix}-green-tg"
  blue_launch_template_name  = "${var.project_prefix}-blue-template"
  green_launch_template_name = "${var.project_prefix}-green-template"
  blue_asg_name              = "${var.project_prefix}-blue-asg"
  green_asg_name             = "${var.project_prefix}-green-asg"

  common_tags = {
    Project   = var.project_prefix
    ManagedBy = "Terraform"
  }
}

# --- ДАНІ ПРО ПРЕ-КРЕАТЕД ІНФРАСТРУКТУРУ ---
data "aws_vpc" "pre_created" {
  tags = {
    Name = "${var.project_prefix}-vpc"
  }
}

data "aws_subnet" "public1" {
  tags = {
    Name = "${var.project_prefix}-public-subnet1"
  }
}

data "aws_subnet" "public2" {
  tags = {
    Name = "${var.project_prefix}-public-subnet2"
  }
}

data "aws_security_group" "ssh" {
  name = "${var.project_prefix}-sg-ssh"
}

data "aws_security_group" "http" {
  name = "${var.project_prefix}-sg-http"
}

data "aws_security_group" "lb" {
  name = "${var.project_prefix}-sg-lb"
}

# --- TARGET GROUPS ---
resource "aws_lb_target_group" "blue" {
  name        = local.blue_target_group_name
  port        = 80
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.pre_created.id
  target_type = "instance"

  health_check {
    path                = "/"
    port                = "80"
    protocol            = "HTTP"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 3
    interval            = 15
  }

  tags = local.common_tags
}

resource "aws_lb_target_group" "green" {
  name        = local.green_target_group_name
  port        = 80
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.pre_created.id
  target_type = "instance"

  health_check {
    path                = "/"
    port                = "80"
    protocol            = "HTTP"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 3
    interval            = 15
  }

  tags = local.common_tags
}

# --- APPLICATION LOAD BALANCER ---
resource "aws_lb" "main" {
  name               = local.load_balancer_name
  internal           = false
  load_balancer_type = "application"
  security_groups    = [data.aws_security_group.lb.id]
  subnets            = [data.aws_subnet.public1.id, data.aws_subnet.public2.id]

  tags = local.common_tags
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "forward"

    forward {
      target_group {
        arn    = aws_lb_target_group.blue.arn
        weight = var.blue_weight
      }

      target_group {
        arn    = aws_lb_target_group.green.arn
        weight = var.green_weight
      }
    }
  }
}

# --- LAUNCH TEMPLATES ---
resource "aws_launch_template" "blue" {
  name          = local.blue_launch_template_name
  image_id      = var.ami_id
  instance_type = "t2.micro"

  vpc_security_group_ids = [data.aws_security_group.ssh.id, data.aws_security_group.http.id]

  user_data = base64encode(<<-EOF
              #!/bin/bash
              apt-get update -y
              apt-get install -y apache2
              systemctl start apache2
              systemctl enable apache2
              echo "<h1>Blue Environment</h1>" > /var/www/html/index.html
              EOF
  )

  tags = local.common_tags
}

resource "aws_launch_template" "green" {
  name          = local.green_launch_template_name
  image_id      = var.ami_id
  instance_type = "t2.micro"

  vpc_security_group_ids = [data.aws_security_group.ssh.id, data.aws_security_group.http.id]

  user_data = base64encode(<<-EOF
              #!/bin/bash
              apt-get update -y
              apt-get install -y apache2
              systemctl start apache2
              systemctl enable apache2
              echo "<h1>Green Environment</h1>" > /var/www/html/index.html
              EOF
  )

  tags = local.common_tags
}

# --- AUTO SCALING GROUPS ---
resource "aws_autoscaling_group" "blue" {
  name                = local.blue_asg_name
  vpc_zone_identifier = [data.aws_subnet.public1.id, data.aws_subnet.public2.id]
  target_group_arns   = [aws_lb_target_group.blue.arn]
  desired_capacity    = 1
  max_size            = 2
  min_size            = 1

  launch_template {
    id      = aws_launch_template.blue.id
    version = "$Latest"
  }

  instance_refresh {
    strategy = "Rolling"
  }
}

resource "aws_autoscaling_group" "green" {
  name                = local.green_asg_name
  vpc_zone_identifier = [data.aws_subnet.public1.id, data.aws_subnet.public2.id]
  target_group_arns   = [aws_lb_target_group.green.arn]
  desired_capacity    = 1
  max_size            = 2
  min_size            = 1

  launch_template {
    id      = aws_launch_template.green.id
    version = "$Latest"
  }

  instance_refresh {
    strategy = "Rolling"
  }
}