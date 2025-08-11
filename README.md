# Accounting Suite Template

This repository provides a minimal starter template for building a multi‑tenant accounting system using Go, gRPC, React Native, PostgreSQL, and Kubernetes.  It includes a basic monorepo layout with a sample general ledger (GL) service, database schema migrations, gRPC API definitions, a simple React Native client, Helm chart snippets for Kubernetes deployment, and a GitHub Actions workflow for continuous integration.

The goal of this template is to help you get an MVP running quickly.  You can extend each component to add accounts receivable/payable modules, tax calculation, reporting, and other features as your project evolves.

## Repository Structure

```
accounting/
├─ services/
│  └─ gl-ledger/
│     ├─ main.go                  # M：加入 GetTrialBalance & imports
│     └─ main_test.go             # A：新增基本測試
├─ db/
│  └─ migrations/
│     ├─ 001_init.sql             # 你既有的初始化
│     └─ 002_perf_indexes.sql     # A：新增索引 migration（這次新增）
├─ proto/
│  └─ gl/
│     └─ v1/
│        └─ ledger.proto          # （確認已含 GetTrialBalance 定義與 HTTP 映射）
├─ apps/
│  └─ mobile/
│     └─ App.tsx                  # RN Demo（可選）
├─ docker-compose.yml
├─ Makefile
└─ （其他既有檔案）
```

See the individual directories for more details.