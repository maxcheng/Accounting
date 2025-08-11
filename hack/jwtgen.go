package main

import (
	"flag"
	"fmt"
	"os"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

func main() {
	tenant := flag.String("tenant", "", "tenant id")
	exp := flag.Duration("exp", time.Hour, "expiry duration")
	flag.Parse()

	sec := os.Getenv("AUTH_JWT_HS256_SECRET")
	if sec == "" {
		sec = "devsecret"
	}

	claims := jwt.MapClaims{
		"tenant_id": *tenant,
		"exp":       time.Now().Add(*exp).Unix(),
	}
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	s, err := token.SignedString([]byte(sec))
	if err != nil {
		panic(err)
	}
	fmt.Println(s)
}
