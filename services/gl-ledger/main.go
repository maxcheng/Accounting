package main

import (
  "context"
  "log"
  "net"
  "net/http"
  "os"

  glv1
  "github.com/acme/accounting-suite/proto/gl/v1"
  "github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
  "github.com/jackc/pgx/v5/pgxpool"
  "google.golang.org/grpc"

    "crypto/sha256"
  "encoding/hex"
  "strings"

  "google.golang.org/grpc/metadata"
  "google.golang.org/grpc/codes"
  "google.golang.org/grpc/status"
  "google.golang.org/protobuf/encoding/protojson"
)

// server implements the LedgerServiceServer interface and wraps a database connection pool.
type server struct {
  glv1.UnimplementedLedgerServiceServer
  db *pgxpool.Pool
}

// PostEntry inserts a journal entry and its lines into the database inside a transaction.
func (s *server) PostEntry(ctx context.Context, in *glv1.PostEntryRequest) (*glv1.PostEntryResponse, error) {
  tid := in.GetTenantId()
  idem := idemKeyFromCtx(ctx)
  ph := hashPayload(in)

  tx, err := s.db.Begin(ctx)
  if err != nil { return nil, err }
  defer tx.Rollback(ctx)

  // A) 冪等：先佔位，再 FOR UPDATE 讀取
  if idem != "" {
    // 佔位（若已存在則不動）
    _, _ = tx.Exec(ctx, `
      INSERT INTO gl_idempotency(tenant_id, idempotency_key, payload_hash)
      VALUES ($1,$2,$3)
      ON CONFLICT (tenant_id, idempotency_key) DO NOTHING
    `, tid, idem, ph)

    var entryID *string
    var oldHash *string
    err = tx.QueryRow(ctx, `
      SELECT entry_id, payload_hash FROM gl_idempotency
      WHERE tenant_id=$1 AND idempotency_key=$2
      FOR UPDATE
    `, tid, idem).Scan(&entryID, &oldHash)
    if err != nil {
      if err == pgx.ErrNoRows {
        return nil, status.Error(codes.Internal, "idempotency bookkeeping failed")
      }
      return nil, err
    }
    if entryID != nil && *entryID != "" {
      if oldHash != nil && *oldHash != ph {
        return nil, status.Error(codes.AlreadyExists, "idempotency key conflicts with different payload")
      }
      return &glv1.PostEntryResponse{EntryId: *entryID}, nil
    }
  }

  // B) 入帳（沿用你原本的寫法；示意如下）
  var newEntryID string
  if err := tx.QueryRow(ctx, `
    INSERT INTO gl_entry (tenant_id, voucher_no, posted_at, currency)
    VALUES ($1,$2,$3,$4)
    RETURNING id
  `, tid, in.GetVoucherNo(), in.GetDate(), in.GetCurrency()).Scan(&newEntryID); err != nil {
    // 唯一鍵衝突 → AlreadyExists
    return nil, status.Error(codes.AlreadyExists, "duplicate voucher_no in tenant")
  }

  for _, ln := range in.GetLines() {
    if _, err := tx.Exec(ctx, `
      INSERT INTO gl_line (entry_id, account_code, debit, credit)
      VALUES ($1,$2,$3,$4)
    `, newEntryID, ln.GetAccountCode(), ln.GetDebit(), ln.GetCredit()); err != nil {
      return nil, status.Error(codes.InvalidArgument, fmt.Sprintf("line invalid: %v", err))
    }
  }

  // C) 完成冪等紀錄
  if idem != "" {
    if _, err := tx.Exec(ctx, `
      UPDATE gl_idempotency
         SET entry_id=$3
       WHERE tenant_id=$1 AND idempotency_key=$2
    `, tid, idem, newEntryID); err != nil {
      return nil, err
    }
  }

  if err := tx.Commit(ctx); err != nil { return nil, err }
  return &glv1.PostEntryResponse{EntryId: newEntryID}, nil
}

// GetTrialBalance aggregates debit/credit totals for a given period per account.
func (s *server) GetTrialBalance(ctx context.Context, in *glv1.GetTrialBalanceRequest) (*glv1.GetTrialBalanceResponse, error) {
  // This simple example aggregates by account code and name for the month.
  rows, err := s.db.Query(ctx, `
    SELECT a.code, a.name,
           SUM(l.debit) AS debit,
           SUM(l.credit) AS credit,
           SUM(l.debit - l.credit) AS balance
    FROM gl_account a
    JOIN gl_line l ON a.code = l.account_code
    WHERE a.tenant_id = $1
      AND l.entry_id IN (
        SELECT id FROM gl_entry WHERE tenant_id = $1 AND to_char(posted_at, 'YYYY-MM') = $2
      )
    GROUP BY a.code, a.name
    ORDER BY a.code
  `, in.TenantId, in.Period)
  if err != nil {
    return nil, err
  }
  defer rows.Close()

  resp := &glv1.GetTrialBalanceResponse{}
  for rows.Next() {
    var r glv1.TrialBalanceRow
    if err := rows.Scan(&r.AccountCode, &r.AccountName, &r.Debit, &r.Credit, &r.Balance); err != nil {
      return nil, err
    }
    resp.Rows = append(resp.Rows, &r)
  }
  return resp, nil
}

func main() {
  dsn := os.Getenv("POSTGRES_DSN")
  if dsn == "" {
    // fallback to local Postgres for development
    dsn = "postgres://acct:acct@localhost:5432/acct?sslmode=disable"
  }
  ctx := context.Background()
  db, err := pgxpool.New(ctx, dsn)
  if err != nil {
    log.Fatal(err)
  }
  defer db.Close()

  // gRPC server for internal RPC calls
  grpcSrv := grpc.NewServer()
  glv1.RegisterLedgerServiceServer(grpcSrv, &server{db: db})

  lis, err := net.Listen("tcp", ":8081")
  if err != nil {
    log.Fatal(err)
  }
  go func() {
    log.Println("gRPC listening on :8081")
    if err := grpcSrv.Serve(lis); err != nil {
      log.Fatal(err)
    }
  }()

  // gRPC‑Gateway for RESTful JSON clients
  mux := runtime.NewServeMux()
  err = glv1.RegisterLedgerServiceHandlerServer(ctx, mux, &server{db: db})
  if err != nil {
    log.Fatal(err)
  }
  httpAddr := ":8080"
  log.Printf("HTTP/REST listening on %s\n", httpAddr)
  if err := http.ListenAndServe(httpAddr, mux); err != nil {
    log.Fatal(err)
  }
}