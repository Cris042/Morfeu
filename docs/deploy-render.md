# Demonstração pública no Render

Uma imagem só ([`deploy/render/Dockerfile`](../deploy/render/Dockerfile)) com Caddy (SPA e `/api`), a API com o worker e um Redis de cache. PostgreSQL e RabbitMQ ficam em serviços externos com plano gratuito.

## Passo a passo

1. **Neon:** crie um projeto, de preferência em `us-east-1`, e copie a connection string **direta** (sem `-pooler` no host).
2. **CloudAMQP:** crie uma instância RabbitMQ do plano Little Lemur, em região próxima, e copie a URL `amqps://`.
3. **Render:** New → Blueprint → este repositório. O `render.yaml` pede só dois valores: `DATABASE_URL` e `RABBITMQ_URL`. Os segredos são gerados pelo Render.
4. Espere `/api/health` responder com `db`, `redis` e `rabbitmq` em `ok`.
5. **Operador (opcional):** o plano gratuito não tem shell, então rode na sua máquina, com a mesma `DATABASE_URL`:

   ```bash
   DATABASE_URL='...' go run ./cmd/morfeu seed-operador -nome "Seu nome" -email voce@exemplo.com
   ```

## O que é simulado

`AMBIENTE=dev`, `MORFEU_GATEWAY=fake` e `EMAIL_PROVEDOR=fake`. Não há cobrança e nenhum e-mail sai: o visitante consulta o ingresso em **Consultar pedido**, com o e-mail e o código da compra. Com `AMBIENTE=producao` a aplicação recusa os dois simuladores (ADR 0010); para esse modo são necessários Stripe de teste e Resend.

O Caddy bloqueia `/api/metrics` e `/api/__teste/emails`. Esta última mostraria o link do ingresso, que é uma credencial, a quem soubesse o e-mail do comprador.

`seed-demo.sql` roda a cada boot e mantém sessões para os próximos 7 dias. O IP usado nos limites de requisição vem do `X-Real-IP` definido pelo Caddy (`PROXY_CONFIAVEL=1`, aceito só do loopback).

## Limites

- O serviço gratuito dorme após 15 minutos sem acesso, e a primeira visita seguinte demora.
- O Redis é efêmero: um reinício zera cache e limites de requisição. Pedidos e reservas ficam no PostgreSQL.
- Os números do teste de carga não valem para este ambiente.
- Este deploy não substitui o da VM (E0c-CD), que segue pendente no [checklist](deploy-checklist.md).
