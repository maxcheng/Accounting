# 2) 套用索引 migration（照你現有流程；以下是最簡單方式）
psql "postgres://acct:acct@localhost:5432/acct?sslmode=disable" -f db/migrations/002_perf_indexes.sql

# 3) 重啟服務
make run-ledger

# 4) 驗證（先種子，再入帳，再查 TB）
docker compose up -d postgres
docker compose exec -T postgres psql -U acct -d acct -c \
"INSERT INTO tenant (id, name) VALUES ('00000000-0000-0000-0000-000000000001','DemoCo') ON CONFLICT DO NOTHING;"
docker compose exec -T postgres psql -U acct -d acct -c \
"INSERT INTO gl_account(tenant_id,code,name,type) VALUES
 ('00000000-0000-0000-0000-000000000001','1101','Cash','ASSET'),
 ('00000000-0000-0000-0000-000000000001','4101','Sales','REVENUE')
ON CONFLICT DO NOTHING;"

curl -X POST http://localhost:8080/v1/ledger/entries \
  -H 'Content-Type: application/json' \
  -d '{
    "tenant_id":"00000000-0000-0000-0000-000000000001",
    "voucher_no":"JV-2025-0001",
    "date":"2025-08-08",
    "currency":"TWD",
    "lines":[
      {"account_code":"1101","debit":1000},
      {"account_code":"4101","credit":1000}
    ]
  }'

curl "http://localhost:8080/v1/ledger/trial-balance?tenant_id=00000000-0000-0000-000000000001&period=2025-08"