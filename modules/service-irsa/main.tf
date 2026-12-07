locals {
  oidc = replace(var.oidc_issuer_url, "https://", "")
}

resource "aws_iam_role" "this" {
  name = "${var.cluster_name}-${var.service_name}-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = ["sts:AssumeRoleWithWebIdentity"]
      Principal = { Federated = var.oidc_provider_arn }
      Condition = {
        StringEquals = {
          "${local.oidc}:aud" = "sts.amazonaws.com"
          "${local.oidc}:sub" = "system:serviceaccount:${var.namespace}:${var.service_name}"
        }
      }
    }]
  })
}

resource "aws_iam_policy" "this" {
  name = "${var.cluster_name}-${var.service_name}"

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = var.policy_statements
  })
}

resource "aws_iam_role_policy_attachment" "this" {
  role       = aws_iam_role.this.name
  policy_arn = aws_iam_policy.this.arn
}
