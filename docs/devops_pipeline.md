# DevOps Pipeline (Concise)

CI: buf gen → lint → tests → build → Trivy/SBOM → push
CD: Helm/Kustomize → Staging e2e/k6 → Manual gate → Argo Rollouts Canary/Blue-Green → Prod
Observability: Prometheus/Grafana, Loki/ELK, OpenTelemetry; Alerts & Runbooks
