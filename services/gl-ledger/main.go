package main

import (
	"context"
	"log"
	"net"
	"net/http"
	"os"

	"errors"
	"time"

	glv1 "github.com/acme/accounting-suite/proto/gl/v1"
	"github.com/grpc-ecosystem/grpc-gateway/v2/runtime"
	"github.com/jackc/pgx/v5/pgxpool"
	"google.golang.org/grpc"

	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgerrcode"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"
)

// server implements the LedgerServiceServer interface and wraps a database connection pool.
type server struct {
	glv1.UnimplementedLedgerServiceServer
	db *pgxpool.Pool
}

// PostEntry inserts a journal entry and its lines into the database inside a transaction.
func (s *server) PostEntry(ctx context.Context, in *glv1.PostEntryRequest) (*glv1.PostEntryResponse, error) {

	tid, ok := tenantFromCtx(ctx)
	if !ok || tid == "" {
		return nil, status.Error(codes.Unauthenticated, "missing JWT")
	}
	if in.GetTenantId() != "" && in.GetTenantId() != tid {
		return nil, status.Error(codes.PermissionDenied, "tenant mismatch")
	}

	tx, err := s.db.Begin(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback(ctx)

	if _, err := tx.Exec(ctx, "SET LOCAL app.tenant_id = $1", tid); err != nil {
		return nil, err
	}

	tx, err := s.db.Begin(ctx)
	if err != nil {
		return nil, err
	}
	// Roll back on error; commit on success.
	defer tx.Rollback(ctx)

	var entryID string
	err = tx.QueryRow(ctx, `
    INSERT INTO gl_entry (tenant_id, voucher_no, posted_at, currency)
    VALUES ($1, $2, $3, $4) RETURNING id
  `,
		in.TenantId,
		in.VoucherNo,
		in.Date,
		in.Currency,
	).Scan(&entryID)
	if err != nil {
		return nil, err
	}

	for i, ln := range in.Lines {
		_, err := tx.Exec(ctx, `
      INSERT INTO gl_line (entry_id, seq, account_code, debit, credit, remark)
      VALUES ($1, $2, $3, $4, $5, $6)
    `,
			entryID,
			i+1,
			ln.AccountCode,
			ln.Debit,
			ln.Credit,
			ln.Remark,
		)
		if err != nil {
			return nil, err
		}
	}

	if err != nil {
		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && pgErr.Code == pgerrcode.UniqueViolation {
			return nil, status.Error(codes.AlreadyExists, "duplicate voucher_no in tenant")
		}
		return nil, status.Error(codes.Internal, "db error")
	}
	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}

	return &glv1.PostEntryResponse{EntryId: entryID}, nil
}

// GetTrialBalance aggregates debit/credit totals for a given period per account.
func (s *server) GetTrialBalance(ctx context.Context, in *glv1.GetTrialBalanceRequest) (*glv1.GetTrialBalanceResponse, error) {
	tid, ok := tenantFromCtx(ctx)
	if !ok || tid == "" {
		return nil, status.Error(codes.Unauthenticated, "missing JWT")
	}
	if in.GetTenantId() != "" && in.GetTenantId() != tid {
		return nil, status.Error(codes.PermissionDenied, "tenant mismatch")
	}

	t, err := time.Parse("2006-01", in.GetPeriod())
	if err != nil {
		return nil, status.Error(codes.InvalidArgument, "period must be YYYY-MM")
	}
	start := t.Format("2006-01-02")
	end := t.AddDate(0, 1, 0).Format("2006-01-02")

	const q = `
    SELECT a.code, a.name,
           COALESCE(SUM(l.debit),0)  AS debit,
           COALESCE(SUM(l.credit),0) AS credit,
           COALESCE(SUM(l.debit - l.credit),0) AS balance
    FROM gl_account a
    LEFT JOIN gl_line  l ON l.account_code = a.code
    LEFT JOIN gl_entry e ON e.id = l.entry_id
         AND e.tenant_id = a.tenant_id
         AND e.posted_at >= $2
         AND e.posted_at <  $3
    WHERE a.tenant_id = $1
    GROUP BY a.code, a.name
    ORDER BY a.code;
  `

	// 用 read-only 交易設定 RLS
	tx, err := s.db.Begin(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback(ctx)
	if _, err := tx.Exec(ctx, "SET LOCAL app.tenant_id = $1", tid); err != nil {
		return nil, err
	}

	rows, err := tx.Query(ctx, q, tid, start, end)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := &glv1.GetTrialBalanceResponse{}
	for rows.Next() {
		var r glv1.TrialBalanceRow
		if err := rows.Scan(&r.AccountCode, &r.AccountName, &r.Debit, &r.Credit, &r.Balance); err != nil {
			return nil, err
		}
		out.Rows = append(out.Rows, &r)
	}
	return out, nil
}

func main() {

	// 初始化 JWT 密鑰
	secret := os.Getenv("AUTH_JWT_HS256_SECRET")
	if secret == "" { // 開發用預設值
		secret = "devsecret"
	}
	hsSecret = []byte(secret)

	// gRPC 如原本
	// ...

	// REST (grpc-gateway)
	mux := runtime.NewServeMux()
	ctx := context.Background()
	err = glv1.RegisterLedgerServiceHandlerServer(ctx, mux, &server{db: db})
	if err != nil {
		log.Fatal(err)
	}

	log.Println("HTTP :8080")
	// 用 authMiddleware 包住 mux
	log.Fatal(http.ListenAndServe(":8080", authMiddleware(mux)))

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
