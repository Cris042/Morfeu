-- Programação da demonstração pública. Idempotente: roda a cada boot e só
-- acrescenta os dias que faltam (3 salas × 7 dias × 3 horários de São Paulo).
\set ON_ERROR_STOP on
BEGIN;

INSERT INTO salas (nome, layout)
VALUES
    ('Sala Demo 1', '{"fileiras":8,"colunas":12,"vaos":[{"fileira":"H","coluna":1},{"fileira":"H","coluna":12}],"pcd":[{"fileira":"A","coluna":1},{"fileira":"A","coluna":12}]}'),
    ('Sala Demo 2', '{"fileiras":6,"colunas":10,"vaos":[],"pcd":[{"fileira":"A","coluna":1}]}'),
    ('Sala Demo 3', '{"fileiras":5,"colunas":8,"vaos":[],"pcd":[{"fileira":"A","coluna":1}]}')
ON CONFLICT (nome) DO NOTHING;

-- Até 180 min de filme + 20 min de limpeza cabem entre dois horários (210 min).
WITH elenco AS (
    SELECT id, duracao_min, row_number() OVER (ORDER BY id) - 1 AS pos, count(*) OVER () AS total
    FROM filmes
    WHERE arquivado_em IS NULL AND duracao_min BETWEEN 1 AND 180
), sala AS (
    SELECT id, right(nome, 1)::int AS n FROM salas WHERE nome LIKE 'Sala Demo _'
), grade AS (
    SELECT sala.id AS sala_id, sala.n, h.k,
           ((((now() AT TIME ZONE 'America/Sao_Paulo')::date + d.dia) + h.hora) AT TIME ZONE 'America/Sao_Paulo') AS inicio,
           ((now() AT TIME ZONE 'America/Sao_Paulo')::date + d.dia) - date '2026-01-01' AS dia_abs
    FROM sala
    CROSS JOIN generate_series(1, 7) AS d(dia)
    CROSS JOIN (VALUES (0, time '14:00'), (1, time '17:30'), (2, time '21:00')) AS h(k, hora)
)
INSERT INTO sessoes (filme_id, sala_id, inicio, duracao_min, fim, preco_centavos)
SELECT e.id, g.sala_id, g.inicio, e.duracao_min,
       g.inicio + make_interval(mins => e.duracao_min + 20),
       CASE g.k WHEN 0 THEN 2400 ELSE 3600 END
FROM grade g
JOIN elenco e ON e.pos = (g.dia_abs + g.n + g.k) % e.total
WHERE NOT EXISTS (SELECT 1 FROM sessoes s WHERE s.sala_id = g.sala_id AND s.inicio = g.inicio)
ON CONFLICT DO NOTHING;

COMMIT;
