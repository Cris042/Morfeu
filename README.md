# Morfeu

[![CI](https://github.com/Cris042/Morfeu/actions/workflows/ci.yml/badge.svg)](https://github.com/Cris042/Morfeu/actions/workflows/ci.yml)
[![E2E](https://github.com/Cris042/Morfeu/actions/workflows/e2e.yml/badge.svg)](https://github.com/Cris042/Morfeu/actions/workflows/e2e.yml)

Venda de ingressos de cinema: o cliente escolhe o filme, a sessão e o assento, paga e recebe o ingresso com QR code. O operador cadastra filmes, salas e sessões e pode cancelar pedidos.

É um projeto de estudo. O foco é o que torna esse domínio difícil: **duas pessoas nunca podem comprar o mesmo assento**, e um pagamento nunca pode ficar sem ingresso ou sem estorno.

| Cartaz | Escolha de assentos |
|---|---|
| ![Cartaz com os filmes disponíveis](docs/imagens/cartaz.png) | ![Mapa da sala com dois assentos selecionados](docs/imagens/assentos.png) |

## Como funciona

1. **Reserva:** o assento fica travado por 10 minutos. A garantia é um índice único parcial no PostgreSQL, não um lock em memória ([ADR 0008](docs/adr/0008-trava-de-assento.md)).
2. **Pagamento:** a confirmação chega por webhook assinado. A partir dela a compra só avança; se algo impedir a emissão, a compensação é o estorno ([ADR 0010](docs/adr/0010-saga-do-checkout.md)).
3. **Ingresso:** o evento sai pela outbox, passa pelo RabbitMQ e vira e-mail com QR. O consumidor é idempotente e tem DLQ.
4. **Cancelamento:** o cliente cancela até 2 horas antes da sessão, e o assento volta à venda depois do estorno ([ADR 0011](docs/adr/0011-cancelamento-na-saga.md)).

## Stack

| Camada | Tecnologias |
|---|---|
| API e worker | Go, Echo, sqlc + pgx |
| Dados | PostgreSQL (fonte da verdade), Redis (cache e limites de requisição) |
| Mensageria | RabbitMQ com outbox transacional |
| Web | React, TypeScript, Vite |
| Integrações | Stripe em modo teste, Resend, TMDB (todas opcionais em desenvolvimento) |
| Observabilidade | OpenTelemetry, Prometheus, Grafana, Loki, Tempo |
| Testes | testcontainers, Playwright + axe, k6 |

A API é um monólito modular: um binário, com o modo `api`, `worker` ou `all`. Os diagramas estão em [`doc.md`](doc.md).

## Resultados do teste de carga

Medidos em uma única máquina, com gerador e aplicação juntos. São indicativos e não valem como capacidade de produção.

| Cenário | Resultado |
|---|---|
| Leitura a 300 req/s, 3 execuções de 10 min | p95 abaixo de 5 ms, 0% de erro |
| 20 pessoas disputando o mesmo assento | 601 assentos disputados, exatamente 1 vencedor em cada |
| Compra completa (com pagamento simulado) | 901 de 901 fluxos concluídos, p95 de 37 ms |

Método, ambiente e limites: [relatório de carga](docs/carga/2026-10-01-local.md).

## Rodar localmente

Pré-requisitos: Docker com Compose v2 e Node 24.

```bash
cp .env.docker-compose.example .env.docker-compose
# Troque JWT_SEGREDO pelo resultado de: openssl rand -hex 32
# Para pagar com o botão de teste, acrescente ao arquivo:
#   STRIPE_WEBHOOK_SECRET=<qualquer valor aleatório>

docker compose --profile app up --build -d

cd web
npm ci
VITE_PAGAMENTO_MODO=fake npm run dev
```

A interface abre em <http://localhost:5173> e a API em <http://localhost:8080>. Para ter sessões no cartaz e um operador:

```bash
docker compose exec -T postgres psql -U postgres -d morfeu < deploy/render/seed-demo.sql
docker compose --profile app exec app /app seed-operador -nome "Operador" -email operador@exemplo.com
```

A senha do operador aparece uma única vez, na saída do comando.

## Testes

```bash
go test -race ./...                      # unitários
go test -race -tags=integration ./...    # integração, com containers reais
npm --prefix web test                    # interface
```

Os E2E cobrem a disputa pelo mesmo assento, a compra como convidado e com conta, o cancelamento e o backoffice.

## Publicação

O [`render.yaml`](render.yaml) publica uma demonstração no plano gratuito do Render, com pagamento e e-mail simulados. O passo a passo está em [`docs/deploy-render.md`](docs/deploy-render.md). O deploy de produção planejado, em VM própria, segue o [checklist](docs/deploy-checklist.md) e ainda não foi feito.

## Documentação

- [`doc.md`](doc.md): visão, diagramas, domínio e fluxos críticos
- [`docs/adr/`](docs/adr/README.md): decisões de arquitetura
- [`docs/roadmap.md`](docs/roadmap.md): entregas e marcos
- [`docs/observabilidade.md`](docs/observabilidade.md): métricas, logs, traces e alertas
- [`docs/governanca.md`](docs/governanca.md): como o projeto é desenvolvido com agentes de IA
