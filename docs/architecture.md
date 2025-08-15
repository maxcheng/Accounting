# Architecture (Concise)

- RN → API Gateway（Auth/Rate‑Limit）→ gRPC services（GL/AR/AP/Tax/Report/Sync）。
- Hot：PostgreSQL（分區、RLS、讀寫分離、連線池）。Cold：S3/Iceberg（Presto/Trino）。
- Observability：Prometheus/Grafana、Loki/ELK、Tracing；CD：Helm + Argo Rollouts。
