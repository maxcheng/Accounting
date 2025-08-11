#!/usr/bin/env bash
set -euo pipefail
# Generate code using buf.  Requires buf CLI to be installed.

# Ensure protoc plugins are installed and on PATH
if command -v go >/dev/null 2>&1; then
	# Install protoc plugins if missing
	command -v protoc-gen-go >/dev/null 2>&1 || GOBIN="$(pwd)/.bin" go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
	command -v protoc-gen-go-grpc >/dev/null 2>&1 || GOBIN="$(pwd)/.bin" go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest
	command -v protoc-gen-grpc-gateway >/dev/null 2>&1 || GOBIN="$(pwd)/.bin" go install github.com/grpc-ecosystem/grpc-gateway/v2/protoc-gen-grpc-gateway@latest
	command -v protoc-gen-openapiv2 >/dev/null 2>&1 || GOBIN="$(pwd)/.bin" go install github.com/grpc-ecosystem/grpc-gateway/v2/protoc-gen-openapiv2@latest
	export PATH="$(pwd)/.bin:${PATH}"
fi

buf dep update
buf generate