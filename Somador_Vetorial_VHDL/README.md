# Entrega — Somador_Vetorial_VHDL

**Integrantes:** Jeson Wen Chen; João Junior; Paulo César Vaz.  
**Turma:** 2026.2 — EEL580, Arquitetura de Computadores.

Relatório final: [Relatorio/Somador Vetorial.pdf](Relatorio/Somador%20Vetorial.pdf).  
Fonte do relatório: [Relatorio/LaTeX/main.tex](Relatorio/LaTeX/main.tex).

As instruções e descrições anteriores abaixo são material de apoio. Para o estado
atual, resultados e limitações, consulte o relatório final e
[INSTRUCOES_CODIGO.md](INSTRUCOES_CODIGO.md). Os CSVs e análises históricos foram
preservados como dados de referência; não representam medições novas do trio.
Executáveis e bibliotecas compiladas antigas não acompanham esta entrega:
recompile os códigos antes de executar. Esta organização não realizou simulações
nem benchmarks novos. As referências bibliográficas dos PDFs permanecem pendentes
de inclusão manual, conforme o README de cada relatório.

---

# Relatório de Projeto: Somador/Subtrator Vetorial de 32 bits
## Disciplina: Arquitetura de Computadores

### 1. Contextualização e Objetivos

O presente projeto foi desenvolvido no âmbito da disciplina de Arquitetura de Computadores e teve como objetivo projetar um circuito aritmético vetorial em VHDL, inspirado nas instruções de *Advanced Vector Extension* (AVX) presentes em processadores modernos.

O principal requisito era a criação de um **único circuito combinacional de 32 bits** capaz de realizar operações de soma e subtração sobre vetores de inteiros de diferentes tamanhos (4, 8, 16 e 32 bits). A seleção do tamanho do vetor e da operação (soma/subtração) é controlada por sinais de entrada. Um critério fundamental do projeto era a **orientação a desempenho**, visando baixa latência no cálculo, o que implica em evitar arquiteturas com longa dependência sequencial de propagação de carry.

### 2. Premissas e Arquitetura Adotada

Para atender ao requisito de alta performance, a arquitetura escolhida foi a de um **Somador com Previsão de Carry (Carry-Lookahead Adder - CLA)**. Essa abordagem é superior ao Somador de Propagação (Ripple-Carry Adder) por calcular os *carries* de forma paralela, em vez de esperar que o *carry* se propague sequencialmente do bit menos significativo ao mais significativo.

Seguindo a dica da atividade, o design foi baseado na filosofia de circuitos *bit-sliced* clássicos de alta performance, como a **ALU 74S181** e o gerador de carry-lookahead **74S182**. A implementação foi estruturada em dois níveis hierárquicos de lookahead:

1.  **Nível de Bloco (Slice de 4 bits):** O somador de 32 bits foi dividido em 8 blocos (slices) de 4 bits. Cada bloco é responsável por gerar localmente os sinais **Group Propagate (`p_group`)** e **Group Generate (`g_group`)**. Isso é análogo ao que um chip 74S181 faria.
2.  **Nível Global (Entre Blocos):** Uma unidade de lógica de lookahead central (análoga ao 74S182) recebe os sinais `p_group` e `g_group` de todos os 8 blocos e calcula, em paralelo, o carry de entrada (`c_group_in`) para cada um deles.

Essa estrutura hierárquica garante que o atraso de propagação do carry cresça de forma logarítmica com o número de bits, em vez de linear, resultando em um circuito significativamente mais rápido.

### 3. Detalhamento da Implementação em VHDL

O código VHDL (`vector_adder_subtractor.vhd`) foi estruturado em seis passos lógicos principais para clareza e modularidade.

#### PASSO 1: Preparação do Operando B
A seleção entre soma e subtração é feita utilizando a propriedade do complemento de dois, onde `A - B` é equivalente a `A + not(B) + 1`. O sinal `mode_i` controla uma operação `XOR` sobre o operando `B` e também serve como o carry de entrada inicial (`cin=1`) para a subtração.

#### PASSO 2: Geração dos Sinais `p` e `g` por Bit
Para cada bit `i`, são calculados os sinais Propagate (`p_bit(i)`) e Generate (`g_bit(i)`).
*   `p_bit(i) <= A_i(i) xor b_modified(i)`
*   `g_bit(i) <= A_i(i) and b_modified(i)`

Estes sinais são a base para toda a lógica de lookahead e são calculados em paralelo para todos os 32 bits.

#### PASSO 3: Geração dos Sinais `P` e `G` por Grupo
Utilizando um laço `generate`, os 32 bits são agrupados em 8 slices de 4 bits. Para cada slice, são calculados os sinais `p_group` e `g_group`, que resumem o comportamento de carry daquele bloco.

#### PASSO 4: Lógica de Lookahead Principal (Entre Grupos)
Este é o núcleo da arquitetura de alta performance, análogo ao chip 74S182. Um `process` combinacional calcula o carry de entrada para cada um dos 8 grupos de forma paralela, baseando-se nos sinais `p_group` e `g_group`. A lógica interna deste processo é controlada pelo sinal `vecSize_i`:
*   **32 bits (`11`):** Uma única cadeia de carry-lookahead contínua é formada, conectando todos os 8 blocos.
*   **16 bits (`10`):** A cadeia de carry é quebrada no meio. Duas somas independentes de 16 bits são realizadas em paralelo.
*   **8 bits (`01`):** A cadeia é quebrada a cada 2 blocos, resultando em quatro somas independentes de 8 bits.
*   **4 bits (`00`):** Cada bloco opera de forma independente, resultando em oito somas de 4 bits.

#### PASSO 5: Propagação de Carry *Dentro* dos Grupos
Dentro de cada slice de 4 bits, a lógica de carry-lookahead também foi implementada. Os carries internos (`c_bit_in`) são calculados em paralelo com base no carry de entrada do grupo (`c_group_in(i)`) e nos sinais `p_bit` e `g_bit` locais. Isso elimina a propagação sequencial de carry também dentro dos blocos.

#### PASSO 6: Cálculo Final da Soma
A soma final é calculada com uma simples operação `XOR` entre o sinal de propagação por bit (`p_bit`) e o sinal de carry de entrada de cada bit (`c_bit_in`), que foi previamente calculado pela lógica de lookahead.

### 4. Testes e Validação

A validação do circuito foi realizada utilizando o simulador **Digital**. Foi criado um circuito de teste (`testbench.dig`) que instancia o módulo VHDL e o conecta a fontes de entrada e saídas.

*   Os casos de teste foram definidos no arquivo `test_cases.tv`, cobrindo todas as combinações de `vecSize_i` e `mode_i` com diferentes valores para os operandos `A_i` e `B_i`.
*   A simulação foi executada, e os resultados foram automaticamente comparados com os valores esperados e registrados no arquivo `teste.csv`.

O circuito passou com sucesso em todos os casos de teste, demonstrando a corretude funcional da implementação para todas as configurações de operação.

### 5. Estrutura do Repositório

Os arquivos do projeto estão organizados da seguinte forma:

*   `vector_adder_subtractor.vhd`: Contém o código-fonte VHDL da entidade e arquitetura do somador/subtrator vetorial.
*   `testbench.dig`: O circuito de simulação construído na ferramenta Digital para testar o módulo VHDL.
*   `test_cases.tv`: Arquivo de vetores de teste contendo os valores de entrada e os resultados esperados para a validação automática.
*   `teste.csv`: Arquivo de saída gerado pelo simulador Digital com os resultados da execução dos casos de teste.

### 6. Conclusão

O projeto cumpriu com sucesso todos os requisitos especificados. Foi desenvolvida uma única unidade de soma/subtração vetorial de 32 bits, configurável para operar com elementos de 4, 8, 16 e 32 bits. A adoção de uma arquitetura Carry-Lookahead hierárquica, inspirada nos CIs clássicos da série 74xx, foi fundamental para atender ao critério de alta performance, resultando em um circuito combinacional com baixa latência e alta eficiência. A validação rigorosa através de vetores de teste garantiu a corretude funcional do projeto.