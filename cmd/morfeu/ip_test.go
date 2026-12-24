package main

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestExtratorDeIP(t *testing.T) {
	casos := []struct {
		nome, conexao, cabecalho string
		proxy                    bool
		quer                     string
	}{
		{"padrão ignora cabeçalho forjado", "203.0.113.9:1234", "1.2.3.4", false, "203.0.113.9"},
		{"proxy local define o IP", "127.0.0.1:1234", "198.51.100.7", true, "198.51.100.7"},
		{"cabeçalho fora do loopback é ignorado", "203.0.113.9:1234", "1.2.3.4", true, "203.0.113.9"},
		{"rede privada também não é confiável", "10.0.0.5:1234", "1.2.3.4", true, "10.0.0.5"},
	}
	for _, c := range casos {
		t.Run(c.nome, func(t *testing.T) {
			r := httptest.NewRequest(http.MethodGet, "/", nil)
			r.RemoteAddr = c.conexao
			r.Header.Set("X-Real-IP", c.cabecalho)
			if got := extratorDeIP(c.proxy)(r); got != c.quer {
				t.Fatalf("IP = %q, quer %q", got, c.quer)
			}
		})
	}
}
