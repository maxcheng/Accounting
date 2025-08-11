## Convenience Makefile for development tasks

.PHONY: gen run-db migrate migrate-docker run-sql seed run-ledger

# Generate gRPC and gateway stubs from proto definitions
gen:
	cd proto && bash gen.sh

# Start local services using docker-compose
run-db:
	docker compose up -d postgres minio

# Apply database migrations
migrate:
		@if command -v psql >/dev/null 2>&1; then \
			psql "postgres://acct:acct@localhost:5432/acct?sslmode=disable" -f db/migrations/001_init.sql; \
		else \
			$(MAKE) migrate-docker; \
		fi

# Run migrations using psql inside the postgres container when psql is not installed locally
migrate-docker:
	docker compose up -d postgres
	# Stream migration SQL into psql inside the container
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 "postgres://acct:acct@localhost:5432/acct?sslmode=disable" -f - < db/migrations/001_init.sql

# Run an arbitrary SQL file inside the postgres container: make run-sql FILE=db/migrations/002_seed.sql
run-sql:
	@test -n "$(FILE)" || (echo "FILE is required. Example: make run-sql FILE=db/migrations/002_seed.sql" && exit 1)
	docker compose up -d postgres
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 "postgres://acct:acct@localhost:5432/acct?sslmode=disable" -f - < $(FILE)

# Seed data for local development
seed:
	$(MAKE) run-sql FILE=db/migrations/002_seed.sql

# Run the GL ledger service locally
run-ledger:
	go run ./services/gl-ledger

##
## Additional targets can be added here as your project evolves
##