# Imagem única da demonstração pública no Render (plano gratuito): Caddy (SPA +
# /api) + API/worker + Redis de cache. PostgreSQL e RabbitMQ são externos.
# Contexto de build: raiz do repositório.
FROM golang:1.25-alpine@sha256:56961d79ea8129efddcc0b8643fd8a5416b4e6228cfd477e3fd61deb2672c587 AS api
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY cmd ./cmd
COPY internal ./internal
RUN CGO_ENABLED=0 GOOS=linux go build -o /morfeu ./cmd/morfeu

FROM node:24-alpine AS web
WORKDIR /web
COPY web/package.json web/package-lock.json ./
RUN npm ci
COPY web ./
# Demonstração: pagamento simulado, sem Stripe (a tela avisa o visitante).
ENV VITE_PAGAMENTO_MODO=fake
RUN npm run build

FROM caddy:2.10-alpine AS caddy

FROM redis:7-alpine
RUN apk add --no-cache bash postgresql-client ca-certificates tzdata
COPY --from=caddy /usr/bin/caddy /usr/local/bin/caddy
WORKDIR /srv/morfeu
COPY --from=api /morfeu ./morfeu
COPY migrations ./migrations
COPY --from=web /web/dist ./web
COPY configs/caddy/seguranca.caddy ./seguranca.caddy
COPY deploy/render/Caddyfile deploy/render/iniciar.sh deploy/render/seed-demo.sql ./
RUN chmod 755 iniciar.sh && chown -R redis:redis /srv/morfeu
USER redis
ENV XDG_DATA_HOME=/tmp XDG_CONFIG_HOME=/tmp
EXPOSE 10000
# Substitui o entrypoint da imagem do Redis.
ENTRYPOINT ["/srv/morfeu/iniciar.sh"]
