package main

import (
	"flag"
	"fmt"
	"os"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

func main() {
	tenant := flag.String("tenant", "", "tenant id (required)")
	exp := flag.Duration("exp", time.Hour, "expiry duration")
	leeway := flag.Duration("leeway", 30*time.Second, "nbf leeway (clock skew)")
	iss := flag.String("iss", "acct-dev", "issuer (optional)")
	aud := flag.String("aud", "", "audience (optional)")
	flag.Parse()

	if *tenant == "" {
		fmt.Fprintln(os.Stderr, "error: -tenant is required")
		os.Exit(2)
	}

	sec := os.Getenv("AUTH_JWT_HS256_SECRET")
	if sec == "" {
		sec = "devsecret"
		fmt.Fprintln(os.Stderr, "warn: using default devsecret; set AUTH_JWT_HS256_SECRET for non-dev")
	}

	now := time.Now().UTC()
	claims := jwt.MapClaims{
		"tenant_id": *tenant,
		"iat":       now.Unix(),
		"nbf":       now.Add(-*leeway).Unix(),
		"exp":       now.Add(*exp).Unix(),
	}
	if *iss != "" {
		claims["iss"] = *iss
	}
	if *aud != "" {
		claims["aud"] = *aud
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	s, err := token.SignedString([]byte(sec))
	if err != nil {
		fmt.Fprintln(os.Stderr, "sign error:", err)
		os.Exit(1)
	}
	fmt.Println(s)
}
