# S&OP para restaurante de delivery: planejamento de capacidade e compras com dados

**Projeto de Parceria Semantix — Profissão Analista de Dados (EBAC)**
Autora: **Thais Oliveira Silva**

> **Pergunta de negócio:** como um restaurante de delivery pode usar o histórico de pedidos para **planejar a capacidade** (cozinha e entregadores por horário) e as **compras de insumos**, evitando filas e atrasos nos picos e ociosidade e desperdício nos vales?

📊 **Dashboard (Looker Studio):** https://datastudio.google.com/reporting/b8491e67-73df-4f8d-8d5f-a181400f4d50
📓 **Notebook da análise:** [`notebooks/01_eda_sop_delivery.ipynb`](notebooks/01_eda_sop_delivery.ipynb)
📄 **Documentação em PDF:** [`docs/documentacao_projeto_semantix.pdf`](docs/documentacao_projeto_semantix.pdf)

---

## 1. O problema

No delivery de comida, a demanda chega concentrada em poucas horas, com o almoço e o jantar respondendo por mais da metade do dia. Ela também muda de um dia da semana para outro e dá saltos em feriados e eventos. A cozinha tem capacidade limitada, os entregadores são escalados com antecedência e os insumos são perecíveis. Por isso, planejar errado custa caro dos dois lados:

- **Planejar abaixo da demanda:** fila na cozinha, atraso na entrega, pedidos cancelados, avaliação ruim no app e perda de posição no ranking da plataforma.
- **Planejar acima da demanda:** equipe ociosa, horas extras desnecessárias, ingredientes vencidos e capital parado em estoque.

Restaurantes pequenos e médios costumam decidir escala e compras "no feeling". O **S&OP (Sales & Operations Planning)** organiza essa decisão em ciclos: previsão de demanda, plano de capacidade, plano de suprimentos e indicadores de acurácia.

**Como os dados ajudam:** o histórico de pedidos mostra *quando* a demanda acontece (hora × dia), *o que* é vendido (mix e curva ABC), *quanto* de cada insumo é consumido e *com que precisão* dá para prever a próxima semana. Com isso, escala, compras e cardápio passam a ser decididos com base em evidência.

## 2. Fontes de dados e coleta

| Fonte | Descrição | Tipo de dado | Método de acesso |
|---|---|---|---|
| **Pizza Place Sales** (Maven Analytics, Data Playground) | Um ano (2015) de pedidos de uma pizzaria: 21.350 pedidos e 48.620 itens, em 4 tabelas relacionais (`orders`, `order_details`, `pizzas`, `pizza_types`) e um dicionário de dados | Estruturado (CSV), relacional | Download direto do Maven Data Playground. A cópia usada está em [`data/raw/`](data/raw) |
| Calendário de feriados (EUA, 2015) | Usado para interpretar os dias atípicos (04/07, Ação de Graças, Natal) | Estruturado (referência pública) | Consulta manual |

**Por que esta base:** é **pública, não confidencial e liberada para estudo**. Ela tem o que o problema precisa (data e hora de cada pedido, itens, tamanhos, preços e ingredientes) e representa bem a operação de um restaurante de delivery. Dados reais de plataformas ou restaurantes são confidenciais e não podem ser usados.

**Qualidade dos dados (verificada no notebook):**
- Nenhum nulo, nenhuma chave duplicada e integridade referencial completa entre as 4 tabelas.
- O arquivo `pizza_types.csv` está em *latin-1*, e não em UTF-8. Isso foi tratado na leitura.
- Há 358 dias com venda e **7 dias sem nenhum pedido** (24 e 25/09, quatro segundas-feiras de outubro e 25/12). Eles foram tratados como loja fechada, e não como demanda zero.

## 3. Modelagem

```
order_details ──(order_id)──> orders          data e hora do pedido
      │
      └──(pizza_id)──> pizzas ──(pizza_type_id)──> pizza_types
                       tamanho, preço              nome, categoria, ingredientes
```

1. **Base analítica no nível do item:** as 4 tabelas são unidas, e a base ganha as variáveis `receita = quantidade × preço`, `hora`, `dia_semana`, `mês` e `semana`.
2. **Padrão hora × dia:** média de pizzas por hora em cada dia da semana e percentis (P50, P90, P95) de pizzas por hora, usados no dimensionamento da capacidade.
3. **Série diária e mensal:** média móvel de 7 dias, outliers pelo método IQR e índice sazonal mensal.
4. **Curva ABC × XYZ:** classes A, B e C pela receita acumulada (80% / 95%) e classes X, Y e Z pelo coeficiente de variação da demanda semanal (≤ 0,25 / ≤ 0,50).
5. **Explosão de insumos:** os ingredientes de cada pizza vendida são contados semana a semana, com mussarela em todas as pizzas, conforme o dicionário de dados. A diferença entre o P90 e a média dá a referência de estoque de segurança.
6. **Previsão semanal:** quatro modelos simples (ingênuo, médias móveis de 4 e 8 semanas e suavização exponencial) testados nas últimas 12 semanas com origem móvel. As métricas são **WMAPE** e **viés**, os indicadores usados no S&OP.
7. **Validação cruzada em SQL:** as mesmas métricas recalculadas com consultas SQL ([`sql/consultas_sop.sql`](sql/consultas_sop.sql)): KPIs, demanda por hora e dia, curva ABC com função de janela, sazonalidade e mix por tamanho.

**Ferramentas:** Python (pandas, numpy, matplotlib, seaborn), SQL (SQLite) e Looker Studio.

## 4. Principais resultados

| KPI (2015) | Valor |
|---|---|
| Receita | US$ 817.860 |
| Pedidos | 21.350 (59,6 por dia) |
| Pizzas | 49.574 (138,5 por dia) |
| Ticket médio | US$ 38,31 (2,32 pizzas por pedido) |

- **Capacidade:** dois picos, o almoço (12h–13h, **26,6%** das pizzas do dia) e o jantar (17h–19h, **30,3%**). A cozinha produz **22 pizzas/h no P90** e **26 no P95**. **Sexta-feira** fica cerca de **19% acima** da média e **domingo** cerca de **16% abaixo**.
- **Sazonalidade:** baixa ao longo do ano (índice mensal entre **0,95 e 1,04**). Os desvios vêm de **eventos**: Ação de Graças (cerca de 265 pizzas/dia), 04/07 e 15/10.
- **Portfólio:** **22 de 32 sabores geram 81% da receita** e todos são AX (alto valor e demanda estável). Os 3 sabores C (Spinach Supreme, Green Garden e Brie Carre) somam 5%. Os tamanhos **XL e XXL representam 1,2%** das pizzas.
- **Insumos:** mussarela em 100% das pizzas (cerca de 952 porções por semana), alho em 56% e tomate em 55%.
- **Previsão:** a **suavização exponencial** teve **WMAPE ≈ 9,8%** e **viés +0,7%**, contra 13,4% do modelo ingênuo. A demanda semanal é de 952 ± 80 pizzas.

## 5. Visualização (Looker Studio)

O dashboard (Looker Studio, hoje chamado Data Studio) resume os KPIs de pizzas e receita, a demanda por dia da semana e por hora (os dois picos de operação), o mix por categoria, a série diária e a curva de receita por sabor (Pareto/ABC).

**Link:** https://datastudio.google.com/reporting/b8491e67-73df-4f8d-8d5f-a181400f4d50

![Dashboard S&OP Delivery](docs/img/dashboard_datastudio.jpg)

A base do painel é [`data/processed/looker_vendas.csv`](data/processed/looker_vendas.csv), agregada por data, hora, dia da semana, sabor, categoria e tamanho. A receita está em centavos (`receita_centavos`) para não depender do separador decimal do idioma da planilha; no painel, o campo calculado `Receita (US$)` = `SUM(receita_centavos)/100`. As demais bases estão em [`data/processed/`](data/processed) e são geradas pelo notebook.

## 6. Conclusões e recomendações

| Frente | Recomendação |
|---|---|
| **Capacidade** | Fazer a escala por faixa horária dimensionada no **P90** (≈22 pizzas/h), com equipe de reserva para o P95. Reforçar às sextas e reduzir aos domingos. Reavaliar o horário após as 22h |
| **Demanda** | Incluir um **calendário de eventos e feriados** no ciclo mensal de S&OP e ajustar a previsão manualmente nessas datas |
| **Previsão** | Usar a **suavização exponencial** como previsão base semanal e acompanhar **WMAPE e viés** todo mês |
| **Portfólio** | Revisar o cardápio: retirar ou substituir os sabores C e os tamanhos XL/XXL, o que simplifica as compras e a produção |
| **Compras** | Montar o plano de compras como **previsão × ficha técnica**, com estoque de segurança pelo P90. Usar **pedido fixo semanal** para os itens AX e compra sob demanda para os de baixo giro |

**Limitações:** a base é fictícia e de uma única loja. Ela não separa os canais (delivery, balcão e salão) e não traz tempo de preparo e de entrega nem consumo em gramas. Com dados reais desses campos, o modelo de capacidade (tempo de ciclo) e o de compras (gramatura) ficariam mais precisos.

## Estrutura do repositório

```
├── data/
│   ├── raw/            # 4 tabelas originais + dicionário de dados
│   └── processed/      # bases agregadas para o dashboard (geradas pelo notebook)
├── notebooks/01_eda_sop_delivery.ipynb   # coleta, limpeza, EDA, previsão e insights
├── sql/consultas_sop.sql                 # consultas SQL de validação
├── docs/documentacao_projeto_semantix.pdf
└── README.md
```

## Como reproduzir

```bash
pip install pandas numpy matplotlib seaborn jupyter
jupyter notebook notebooks/01_eda_sop_delivery.ipynb   # executar todas as células
```
