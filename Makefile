# Enterprise GitOps Platform - Developer Task Runner
SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help
help: ## Display this help message
	@echo "Usage: make [target]"
	@echo ""
	@echo "Targets:"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

.PHONY: fmt
fmt: ## Format Terraform configurations
	@echo "==> Formatting Terraform configurations..."
	terraform -chdir=terraform fmt -recursive

.PHONY: lint
lint: ## Run Terraform format check, Helm lint, and YAML lint
	@echo "==> Checking Terraform formatting..."
	terraform -chdir=terraform fmt -check -diff
	@echo "==> Validating Helm chart templates..."
	helm lint gitops/infrastructure
	@if command -v yamllint >/dev/null 2>&1; then \
		echo "==> Running yamllint..."; \
		yamllint -c .yamllint.yml .; \
	fi

.PHONY: helm-template
helm-template: ## Render infrastructure Helm chart locally
	@echo "==> Rendering infrastructure Helm chart..."
	helm template infrastructure-bootstrap gitops/infrastructure

.PHONY: k8s-validate
k8s-validate: ## Render Helm + Kustomize and validate against Kubernetes JSON schemas
	@echo "==> Validating Kubernetes manifests with kubeconform..."
	helm template infrastructure-bootstrap gitops/infrastructure | kubeconform -summary -schema-location default -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.ResourceAPIGroup}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'
	kubectl kustomize gitops/applications/sample-workload | kubeconform -summary -schema-location default -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.ResourceAPIGroup}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'
	kubeconform -summary -schema-location default -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.ResourceAPIGroup}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' gitops/bootstrap/appprojects.yaml gitops/bootstrap/root-application.yaml

.PHONY: tf-init
tf-init: ## Initialize Terraform providers (backend disabled for local validation)
	@echo "==> Initializing Terraform..."
	terraform -chdir=terraform init -backend=false

.PHONY: tf-validate
tf-validate: tf-init ## Validate Terraform syntax and references
	@echo "==> Validating Terraform syntax and references..."
	terraform -chdir=terraform validate

.PHONY: tf-plan
tf-plan: ## Generate Terraform execution plan against example variables
	@echo "==> Generating Terraform plan..."
	terraform -chdir=terraform init
	terraform -chdir=terraform plan -var-file=terraform.tfvars.example

.PHONY: test
test: tf-validate lint ## Run local CI validation suite
	@echo "==> All validation checks passed successfully!"

.PHONY: clean
clean: ## Clean local cache, state backups, and temp files
	@echo "==> Cleaning cache files..."
	rm -rf terraform/.terraform
	rm -f terraform/terraform.tfstate.backup
