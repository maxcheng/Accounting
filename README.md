# Accounting Suite Template

This repository provides a minimal starter template for building a multi‑tenant accounting system using Go, gRPC, React Native, PostgreSQL, and Kubernetes.  It includes a basic monorepo layout with a sample general ledger (GL) service, database schema migrations, gRPC API definitions, a simple React Native client, Helm chart snippets for Kubernetes deployment, and a GitHub Actions workflow for continuous integration.

The goal of this template is to help you get an MVP running quickly.  You can extend each component to add accounts receivable/payable modules, tax calculation, reporting, and other features as your project evolves.

## Repository Structure

```
accounting-suite/
├─ apps/                 # Front‑end applications
│  └─ mobile/            # React Native app (Expo‑based)
├─ services/             # Back‑end microservices
│  └─ gl-ledger/         # General Ledger service (Go + gRPC)
├─ proto/                # Protocol Buffer definitions and code generation config
├─ db/
│  └─ migrations/        # Database schema migrations
├─ charts/               # Helm charts for Kubernetes deployment
├─ .github/workflows/    # CI/CD pipeline definitions
├─ docker-compose.yml    # Local development services (PostgreSQL, MinIO)
├─ Makefile              # Convenience tasks for building and running
└─ README.md
```

See the individual directories for more details.