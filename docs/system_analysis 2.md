# System Analysis — Multi‑Tenant Accounting Suite

## 0) Purpose & Scope
- 目標：打造可從 1 人到數千人、由單公司擴展至企業集團的 **多租戶會計系統**，涵蓋總帳 (GL)、應收 (AR)、應付 (AP)、稅務 (Tax)、報表 (Reporting)。支援與 ERP/CRM/銀行 API 整合，並符合 IFRS/各國 GAAP、GDPR、ISO 27001 等規範。
- 技術棧：前端 **React Native**；後端 **Go + gRPC/gRPC‑Gateway**；熱資料 **PostgreSQL**；冷資料 **S3/Iceberg (+ Presto/Trino 可選)**；**Kubernetes** 部署；CI/CD 與 DevSecOps 一體化。

## 1) Personas & Use Cases
- 角色：Accountant、Senior Accountant、Auditor、SysAdmin、Group Admin。
- 主要用例（MVP → 後續擴充）：
  1. 初始化租戶（公司、科目表、幣別、稅率）。
  2. 記帳分錄（借貸平衡校驗、幣別換算、憑證號唯一）。
  3. 查詢試算表（按會計期間、公司/部門/專案維度）。
  4. 報表匯出（CSV/PDF），與 ERP/銀行對帳。
  5. 權限控制與稽核（審計軌跡、資料可攜/刪除）。
  6. AR/AP/Tax/Reporting 模組化擴充與關帳流程。

## 2) Functional Requirements
- **GL**：科目管理、分錄、期末結轉、試算表與明細帳。
- **AR**：發票/帳單、收款、折讓/沖銷、帳齡分析。
- **AP**：請款/付款、預付/應付、折讓/沖銷、付款排程。
- **Tax**：稅碼、稅則、稅額計算、國別規則、報表對應。
- **Reporting**：財報模板、部門/專案維度、匯率重估、匯出。
- **Integrations**：ERP/CRM、銀行 API（對帳）、Webhook/事件匯流排。

## 3) Non‑Functional Requirements
- **Performance/Scale**：支援高併發；資料庫分區、讀寫分離、快取與 CQRS；SLO：P50 < 150ms、P95 < 500ms（讀），P95 < 800ms（寫）。
- **Reliability**：多副本、容錯、備援/備份與演練（RPO/RTO 定義）。
- **Security/Compliance**：JWT/OIDC、RBAC、RLS、加密（傳輸+靜態）、審計、GDPR/ISO27001/SOX。
- **Maintainability**：微服務、明確契約（proto）、觀測性、基礎設施即程式碼（IaC）。
- **UX**：多語系/多貨幣、鍵盤快捷、批次操作、離線模式。

## 4) Architecture Overview
```
RN (mobile/web) → API Gateway (gRPC‑Gateway/Rate‑Limit/Auth) → gRPC microservices
                                  │
                                  ├─ Event Bus (Kafka/RabbitMQ)  ←→  Workers (ETL/Reporting)
                                  ├─ Redis (cache/locks)         ├─ Presto/Trino (cold query)
                                  └─ PostgreSQL (hot)  ←→  S3/Iceberg (cold archiving)
Observability: Prometheus/Grafana, Loki/ELK, Tracing; DevSecOps: CI/CD + SBOM + Trivy + Argo Rollouts
```
- **Microservices**：`gl-ledger`（最小可行）、`ar`、`ap`、`tax`、`report`、`sync`（ERP/銀行）。
- **Why Protocol Buffers**：強契約、跨語言高效、單一真實來源（代碼生成）、治理便利（buf/版本）、與 REST 相容（gateway）。

## 5) Data Model (Hot Store / PostgreSQL)
- `tenant`、`gl_account`、`gl_entry`、`gl_line`；唯一鍵 `(tenant_id, voucher_no)`；延遲觸發器檢查借貸合計=0；金額/稅額 **NUMERIC**；`idempotency_key`。
- 索引：`gl_entry(tenant_id, posted_at)`、`gl_line(account_code, entry_id)`；期間分區；避免在可索引欄位上使用函式。
- 多租戶隔離：**shared schema + tenant_id + RLS**；TX 內 `SET LOCAL app.tenant_id=$1`。
- Trial Balance 查詢：`LEFT JOIN + DATE RANGE [start, next_month)`，並 `COALESCE` 避免 NULL。

## 6) API Contract (excerpt)
- `PostEntry`：寫入分錄；違反唯一鍵→`AlreadyExists`；借貸不平衡→`InvalidArgument`；回 `entry_id`。
- `GetTrialBalance(period=YYYY‑MM)`：回各科目彙總；支援分頁；REST 預設參數為 camelCase（`tenantId`）。

## 7) Hot Data Strategy
- 讀寫分離、pgBouncer 連線池、治理長交易；批量寫入用 COPY/批量 INSERT；必要時物化檢視。

## 8) Cold Data & Reporting
- 關帳 +90 日搬移至 S3/Iceberg（ETL + checksum/筆數校驗）；跨層查詢採非同步 + 快取；結果加「來源層級」標記。

## 9) Security, Compliance & RBAC
- OIDC/JWT、RBAC、RLS、密鑰管理（Vault/KMS）、加密（傳輸/靜態）、GDPR/SOX/ISO27001。

## 10) DevSecOps & SRE
- CI：proto 生成、lint、tests、container build、Trivy/SBOM；
- CD：Helm/Kustomize、Staging e2e/k6、Argo Rollouts（Canary/藍綠/自動回滾）；
- Observability：Prometheus/Grafana、Loki/ELK、OpenTelemetry。

## 11) Testing Strategy
- 單元/整合/壓力/安全/財務一致性與平行模擬。

## 12) Risks & Mitigations
- 冷資料延遲→非同步+快取；搬移遺失→checksum/筆數校驗；事件重覆→idempotency key/outbox；DB 瓶頸→分區/索引/讀寫分離。

## 13) Roadmap (P0→P3)
- P0：GL MVP、JWT/RLS、索引+分區、CI/CD、監控/稽核；P1：AR/AP/Tax/報表；P2：冷資料 ETL；P3：多區容災/外掛/AI。
