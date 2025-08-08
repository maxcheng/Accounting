FROM golang:1.22 AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o /out/gl-ledger ./services/gl-ledger

FROM gcr.io/distroless/base-debian12
COPY --from=build /out/gl-ledger /gl-ledger
ENV POSTGRES_DSN=""
EXPOSE 8080 8081
ENTRYPOINT ["/gl-ledger"]