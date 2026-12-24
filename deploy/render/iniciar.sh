#!/usr/bin/env bash
# Sobe Redis (cache), API + worker e Caddy no mesmo container. Se um deles
# cair, o container termina e o Render o reinicia.
set -euo pipefail
cd "$(dirname "$0")"

: "${DATABASE_URL:?defina DATABASE_URL}"
: "${RABBITMQ_URL:?defina RABBITMQ_URL}"
: "${JWT_SEGREDO:?defina JWT_SEGREDO}"

export APP_PORT=8080
export PROXY_CONFIAVEL=1
export BASE_URL_PUBLICA="${BASE_URL_PUBLICA:-${RENDER_EXTERNAL_URL:-http://localhost:${PORT:-10000}}}"

# Redis só escuta no loopback e não grava em disco: guarda cache e limites.
# A senha é gerada a cada boot e vai por arquivo, não por argumento.
senha="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')"
conf="$(mktemp)"
chmod 600 "$conf"
printf 'bind 127.0.0.1\nport 6379\nrequirepass %s\nsave ""\nappendonly no\nmaxmemory 48mb\nmaxmemory-policy allkeys-lru\n' "$senha" >"$conf"
redis-server "$conf" >/dev/null &
export REDIS_URL="redis://:${senha}@127.0.0.1:6379/0"

for _ in $(seq 1 50); do
	REDISCLI_AUTH="$senha" redis-cli ping 2>/dev/null | grep -q PONG && break
	sleep 0.1
done

./morfeu -mode=all &
app=$!

# Sessões de demonstração: sempre há programação para os próximos dias. Espera
# as migrations (rodam no boot da API); falha aqui não derruba o site.
if [ "${DEMO_SEED:-0}" = "1" ]; then
	(
		for _ in $(seq 1 60); do
			if wget -qO- http://127.0.0.1:8080/health >/dev/null 2>&1; then
				psql "$DATABASE_URL" -q -v ON_ERROR_STOP=1 -f seed-demo.sql && echo "seed de demonstração aplicado"
				exit 0
			fi
			sleep 2
		done
		echo "seed de demonstração não aplicado: a API não respondeu" >&2
	) &
fi

caddy run --config Caddyfile --adapter caddyfile &
web=$!

parar() {
	kill -TERM "$web" "$app" 2>/dev/null || true
	wait "$app" 2>/dev/null || true
	exit 0
}
trap parar TERM INT

# Só API e Caddy encerram o container; o subshell do seed termina normalmente.
wait -n "$app" "$web" || true
echo "um processo terminou; encerrando o container" >&2
kill -TERM "$web" "$app" 2>/dev/null || true
exit 1
