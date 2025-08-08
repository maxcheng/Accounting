## Convenience Makefile for development tasks

.PHONY: gen run-db migrate run-ledger

# Generate gRPC and gateway stubs from proto definitions
gen:
	cd proto && bash gen.sh

# Start local services using docker-compose
run-db:
	docker compose up -d postgres minio

# Apply database migrations
migrate:
	psql "postgres://acct:acct@localhost:5432/acct?sslmode=disable" -f db/migrations/001_init.sql

# Run the GL ledger service locally
run-ledger:
	go run ./services/gl-ledger

##
## Additional targets can be added here as your project evolves
##