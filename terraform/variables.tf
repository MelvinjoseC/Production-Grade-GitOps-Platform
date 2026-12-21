variable "aws_region" {
  type        = string
  description = "AWS region to deploy resources into"
  default     = "us-west-2"
}

variable "environment" {
  type        = string
  description = "Target deployment environment"
  default     = "production"
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the VPC"
  default     = "10.0.0.0/16"

  validation {
    condition     = can(regex("^([0-9]{1,3}\\.){3}[0-9]{1,3}/[0-9]{1,2}$", var.vpc_cidr))
    error_message = "The vpc_cidr value must be a valid CIDR block (e.g., 10.0.0.0/16)."
  }
}

variable "availability_zones" {
  type        = list(string)
  description = "List of availability zones to distribute subnets"
  default     = ["us-west-2a", "us-west-2b", "us-west-2c"]
}

variable "single_nat_gateway" {
  type        = bool
  description = "Set to true to provision a single shared NAT Gateway for cost-efficiency. Set to false to provision a NAT Gateway per Availability Zone for production-grade high availability."
  default     = false
}

variable "cluster_name" {
  type        = string
  description = "Name of the EKS cluster"
  default     = "gitops-eks-prod"
}

variable "cluster_version" {
  type        = string
  description = "Kubernetes control plane version"
  default     = "1.30"

  validation {
    condition     = contains(["1.28", "1.29", "1.30", "1.31"], var.cluster_version)
    error_message = "The cluster_version must be a supported EKS Kubernetes version: 1.28, 1.29, 1.30, or 1.31."
  }
}

variable "eks_endpoint_public_access" {
  type        = bool
  description = "Whether the EKS cluster API server public endpoint is enabled"
  default     = true
}

variable "eks_public_access_cidrs" {
  type        = list(string)
  description = "List of CIDR blocks allowed to reach the EKS public API endpoint (restrict to VPN/CI CIDRs in production)"
  default     = ["0.0.0.0/0"]

  validation {
    condition     = alltrue([for cidr in var.eks_public_access_cidrs : can(cidrhost(cidr, 0))])
    error_message = "Every entry in eks_public_access_cidrs must be a valid IPv4 CIDR block."
  }
}

variable "node_groups" {
  type = map(object({
    instance_types = list(string)
    min_size       = number
    max_size       = number
    desired_size   = number
    capacity_type  = string # ON_DEMAND or SPOT
    disk_size      = optional(number, 50)
    taints = optional(list(object({
      key    = string
      value  = optional(string)
      effect = string
    })), [])
  }))
  description = "Configuration for EKS managed node groups"
  default = {
    system = {
      instance_types = ["t3.medium"]
      min_size       = 2
      max_size       = 4
      desired_size   = 2
      capacity_type  = "ON_DEMAND"
      disk_size      = 50
    }
    workload = {
      instance_types = ["m5.large"]
      min_size       = 2
      max_size       = 10
      desired_size   = 2
      capacity_type  = "ON_DEMAND"
      disk_size      = 50
    }
  }
}

variable "external_secrets_path_prefix" {
  type        = string
  description = "Allowed prefix path in AWS Secrets Manager and SSM Parameter Store for External Secrets Operator access"
  default     = "gitops/"
}

variable "external_dns_hosted_zone_arns" {
  type        = list(string)
  description = "List of Route53 Hosted Zone ARNs that External-DNS is authorized to manage"
  default     = ["arn:aws:route53:::hostedzone/*"]
}

variable "monthly_budget_limit_usd" {
  type        = string
  description = "Monthly AWS cost budget limit in USD"
  default     = "100"

  validation {
    condition     = can(tonumber(var.monthly_budget_limit_usd)) && tonumber(var.monthly_budget_limit_usd) > 0
    error_message = "monthly_budget_limit_usd must be a positive numeric string."
  }
}

variable "budget_alert_emails" {
  type        = list(string)
  description = "Email addresses notified when AWS cost exceeds 80% actual or 100% forecasted monthly budget"
  default     = ["alert-devops@example.com"]

  validation {
    condition     = length(var.budget_alert_emails) > 0
    error_message = "At least one email address must be specified in budget_alert_emails."
  }
}

variable "budget_time_period_start" {
  type        = string
  description = "Start date for the AWS monthly budget period (YYYY-MM-DD_HH:MM)"
  default     = "2026-01-01_00:00"
}
