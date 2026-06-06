variable "aws_region" {
  type        = string
  description = "AWS region for deploying resources"
}

variable "project_prefix" {
  type        = string
  description = "Unique project prefix for dynamic naming"
}

variable "blue_weight" {
  type        = number
  description = "Traffic weight for the Blue environment"
}

variable "green_weight" {
  type        = number
  description = "Traffic weight for the Green environment"
}

variable "ami_id" {
  type        = string
  description = "The AMI ID for EC2 instances"
}