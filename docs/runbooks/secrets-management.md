# Secrets Management with External Secrets Operator & AWS Secrets Manager

## Overview
This platform strictly adheres to the GitOps principle: **Never commit plaintext secrets to Git**. Secrets are stored in AWS Secrets Manager and synchronized into native Kubernetes Secrets via the **External Secrets Operator (ESO)** and IAM Roles for Service Accounts (IRSA).

---

## 1. How External Secrets Synchronization Works

```mermaid
sequenceDiagram
    autonumber
    actor DevOps as DevOps Engineer
    participant AWS as AWS Secrets Manager
    participant ESO as External Secrets Operator
    participant K8s as Kubernetes API (Secret)
    participant Pod as Application Pod

    DevOps->>AWS: Create/Update Secret (e.g. /gitops/apps/database)
    ESO->>AWS: Poll secret value using IRSA assume-role token
    AWS-->>ESO: Return JSON secret payload
    ESO->>K8s: Create or reconcile native Secret (app-db-secret)
    Pod->>K8s: Mount Secret as EnvVar or Volume
```

---

## 2. Provisioning Secrets in AWS Secrets Manager

Use the AWS CLI to store secrets within the authorized `gitops/*` or `/gitops/*` path prefix (`terraform/irsa.tf` normalizes `var.external_secrets_path_prefix` to permit both forms and enforces `sts.amazonaws.com` audience validation):

```bash
# Platform secret: Grafana Admin Credentials (referenced by kube-prometheus-stack)
aws secretsmanager create-secret \
  --name "/gitops/monitoring/grafana" \
  --description "Grafana admin credentials synced via ESO" \
  --secret-string '{"admin-user":"admin","admin-password":"<STRONG_PASSWORD>"}' \
  --region us-west-2

# Workload secret: Sample Workload (referenced by gitops/applications/sample-workload/external-secret.yaml)
aws secretsmanager create-secret \
  --name "/gitops/apps/demo-api" \
  --description "Configuration secrets for demo API" \
  --secret-string '{"API_KEY":"replace-me","DB_HOST":"postgres.internal"}' \
  --region us-west-2
```

---

## 3. Declaring an `ExternalSecret` Manifest

Create an `ExternalSecret` manifest in your workload directory:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: database-credentials
  namespace: apps
spec:
  refreshInterval: 1h             # How often ESO reconciles with AWS
  secretStoreRef:
    name: aws-secrets-manager     # References ClusterSecretStore
    kind: ClusterSecretStore
  target:
    name: database-credentials    # The native K8s Secret to generate
    creationPolicy: Owner
  data:
    - secretKey: DB_USER
      remoteRef:
        key: /gitops/apps/database
        property: DB_USER
    - secretKey: DB_PASSWORD
      remoteRef:
        key: /gitops/apps/database
        property: DB_PASSWORD
```

---

## 4. Troubleshooting ESO Synchronization Failures

### Check ExternalSecret Status
```bash
kubectl describe externalsecret database-credentials -n apps
```

### Common Errors:
1. **`AccessDeniedException`**:
   - Verify that the IAM Role ARN specified in `gitops/infrastructure/values.yaml` has the policy attached from `terraform/irsa.tf`.
   - Verify the secret name starts with `gitops/` or `/gitops/` matching the normalized resource ARN constraints in `terraform/irsa.tf`.
2. **`ResourceNotFoundException`**:
   - Verify the secret exists in the specified AWS region (`us-west-2`).
3. **ClusterSecretStore Not Ready**:
   ```bash
   kubectl get clustersecretstore aws-secrets-manager
   ```
