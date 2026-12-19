-- =====================================================================
-- Consultas SQL de apoio ao S&OP - Projeto Semantix (restaurante de delivery)
-- Base: Pizza Place Sales (Maven Analytics) - tabelas orders, order_details, pizzas, pizza_types
-- Sintaxe testada em SQLite (as funções de data usam strftime - no MySQL, troque por HOUR()/DAYOFWEEK()/DATE_FORMAT()).
-- =====================================================================

-- Q1 - KPIs do ano: pedidos, pizzas, receita e ticket médio
SELECT COUNT(DISTINCT o.order_id)                                   AS pedidos,
       SUM(od.quantity)                                             AS pizzas,
       ROUND(SUM(od.quantity * p.price), 2)                         AS receita,
       ROUND(SUM(od.quantity * p.price) / COUNT(DISTINCT o.order_id), 2) AS ticket_medio
FROM order_details od
JOIN orders o ON o.order_id = od.order_id
JOIN pizzas p ON p.pizza_id = od.pizza_id;

-- Q2 - Demanda por hora do dia (pizzas e média por dia de operação) - dimensionamento de equipe
SELECT CAST(strftime('%H', o.time) AS INTEGER)                      AS hora,
       SUM(od.quantity)                                             AS pizzas,
       ROUND(SUM(od.quantity) * 1.0 / (SELECT COUNT(DISTINCT date) FROM orders), 1) AS pizzas_por_dia
FROM order_details od
JOIN orders o ON o.order_id = od.order_id
GROUP BY hora
ORDER BY pizzas DESC;

-- Q3 - Demanda média por dia da semana (0 = domingo no SQLite)
SELECT strftime('%w', o.date)                                       AS dia_semana,
       ROUND(SUM(od.quantity) * 1.0 / COUNT(DISTINCT o.date), 1)    AS pizzas_media_dia
FROM order_details od
JOIN orders o ON o.order_id = od.order_id
GROUP BY dia_semana
ORDER BY pizzas_media_dia DESC;

-- Q4 - Curva ABC: receita por tipo de pizza com participação acumulada (função de janela)
WITH receita_tipo AS (
    SELECT pt.name, pt.category, SUM(od.quantity * p.price) AS receita
    FROM order_details od
    JOIN pizzas p       ON p.pizza_id = od.pizza_id
    JOIN pizza_types pt ON pt.pizza_type_id = p.pizza_type_id
    GROUP BY pt.name, pt.category
)
SELECT name, category, ROUND(receita, 2) AS receita,
       ROUND(100.0 * SUM(receita) OVER (ORDER BY receita DESC) / SUM(receita) OVER (), 1) AS pct_acumulado,
       CASE WHEN 100.0 * SUM(receita) OVER (ORDER BY receita DESC) / SUM(receita) OVER () <= 80 THEN 'A'
            WHEN 100.0 * SUM(receita) OVER (ORDER BY receita DESC) / SUM(receita) OVER () <= 95 THEN 'B'
            ELSE 'C' END AS classe_abc
FROM receita_tipo
ORDER BY receita DESC;

-- Q5 - Vendas por mês (visão de sazonalidade para o plano mensal)
SELECT strftime('%m', o.date)                                       AS mes,
       COUNT(DISTINCT o.date)                                       AS dias_operando,
       SUM(od.quantity)                                             AS pizzas,
       ROUND(SUM(od.quantity) * 1.0 / COUNT(DISTINCT o.date), 1)    AS pizzas_por_dia
FROM order_details od
JOIN orders o ON o.order_id = od.order_id
GROUP BY mes
ORDER BY mes;

-- Q6 - Mix por tamanho (impacta massa, queijo e embalagem)
SELECT p.size, SUM(od.quantity) AS pizzas, ROUND(SUM(od.quantity * p.price), 2) AS receita
FROM order_details od
JOIN pizzas p ON p.pizza_id = od.pizza_id
GROUP BY p.size
ORDER BY pizzas DESC;
