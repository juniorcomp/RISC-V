# AGENTS.md — Diretrizes de Implementação (Arquitetura de Computadores)

Este documento define as regras, restrições arquiteturais e melhores práticas que agentes de IA devem seguir ao auxiliar no desenvolvimento das atividades práticas e projetos da disciplina de Arquitetura de Computadores (simulador **Digital**, VHDL/Verilog e RISC-V).

## 1. Ambiente e Ferramentas Alvo

* **Simulador:** Digital (lógica digital e integração com blocos VHDL/Verilog).

* **Linguagens:** VHDL ou Verilog compatíveis com a síntese/simulação do Digital (evitar construções comportamentais não sintetizáveis fora de testbenches).

* **Arquitetura Base:** RISC-V 32 bits (RV32I) com pipeline de pelo menos 5 estágios (referência: **Figura 4.66** do livro-texto, incluindo lógica de *forwarding* e detecção de *hazards* não detalhada na figura).

## 2. Regras Inegociáveis de Hardware (Restrições do Projeto)

1. **Proibição de Blocos Prontos de Múltiplos Bits:**

   * **NUNCA** utilize blocos combinacionais de múltiplos bits nativos do Digital para operações aritméticas/lógicas principais, especialmente blocos de **ALU**.

   * Toda a lógica da ALU, somadores/subtratores e unidades vetoriais deve ser projetada explicitamente em módulos VHDL/Verilog.

2. **Observabilidade e Depuração (Debug):**

   * Todos os módulos VHDL/Verilog devem exportar seus sinais e estados internos relevantes como portas de saída (ex.: sinal de `carry`, flags de controle, sinais de *stall*/*flush*, registradores de pipeline) para permitir aferição no simulador.

3. **Memórias e Controle de Carga:**

   * Utilize memórias de instruções (ROM) e de dados (RAM) **distintas** (arquitetura Harvard modificada no nível de cache/memória do projeto), entregando 1 palavra por ciclo.

   * Ambas devem suportar **carga de dados assíncrona**.

   * A CPU deve possuir um sinal de `reset` e um mecanismo de pausa/habilitação que impeça a operação durante a carga de dados, **mantendo o estado interno corrente** intacto.

4. **Orientação a Desempenho e Economia de Recursos:**

   * Projete circuitos combinacionais visando **baixa latência** (ex.: uso de técnicas *Carry-Lookahead* inspiradas em CIs *bit-sliced* como 74S182 / 74S181 em vez de *ripple-carry* puro).

   * Evite desperdício de recursos lógicos além do estritamente necessário.

## 3. Especificações por Módulo / Etapa

### 3.1. Atividade Prática AVX (Somador/Subtrator Vetorial de 32 bits)

* **Circuito Único Combinacional:** Um único módulo deve operar sobre vetores de inteiros de **4, 8, 16 e 32 bits**, controlando a propagação/quebra de *carry* entre os limites de cada elemento.

* **Interface Obrigatória (Top-Level para Testvector):**

  * `A_i`: `std_logic_vector(31 DOWNTO 0)` — Operando A.

  * `B_i`: `std_logic_vector(31 DOWNTO 0)` — Operando B.

  * `mode_i`: `std_logic` — Modo (`0` = Soma, `1` = Subtração).

  * `vecSize_i`: `std_logic_vector(1 DOWNTO 0)` — Tamanho do elemento (`00` = 4 bits, `01` = 8 bits, `10` = 16 bits, `11` = 32 bits).

  * `S_o`: `std_logic_vector(31 DOWNTO 0)` — Resultado de 32 bits.

* **Validação:** Deve incluir circuito de teste compatível com **testvectors** no Digital.

### 3.2. Projeto CPU Parte 1 (RV32I Pipelined)

* **Pipeline:** Mínimo de 5 estágios (`IF`, `ID`, `EX`, `MEM`, `WB`), apenas pipeline de inteiros (sem S-Mode).

* **Conjunto de Instruções Obrigatório:**

  * Aritméticas/Lógicas Tipo-R e Tipo-I: `add`, `addi`, `sub`, `and`, `andi`, `or`, `ori`, `xor`, `xori`, `sll`, `slli`, `srl`, `srli`.

  * Endereçamento/Constantes: `auipc`, `lui`.

  * Memória: `lw`, `sw`.

  * Controle de Fluxo: `jal`, `jalr`, `beq`, `bne`.

### 3.3. Projeto CPU Parte 2 (Extensão Vetorial)

* **Retrocompatibilidade:** Deve manter suporte integral a todas as instruções RV32I da Parte 1.

* **Instruções Vetoriais Obrigatórias:** Versões vetoriais de `add`, `addi`, `auipc`, `sub`, `sll`, `slli`, `srl`, `srli`.

* **Codificação ISA:** As novas instruções devem seguir estritamente a filosofia de codificação do padrão RISC-V (ex.: uso de *opcodes* customizados `custom-0`/`custom-1` e campos `funct3`/`funct7` para codificar o `vecSize`). A abordagem escolhida deve ser documentada.

## 4. Boas Práticas de Codificação VHDL/Verilog

* **Nomenclatura Padronizada:**

  * Sufixo `_i` para entradas, `_o` para saídas, `_s` para sinais internos (VHDL) ou prefixos claros.

  * Nomes descritivos para estágios do pipeline (ex.: `if_id_pc_s`, `id_ex_alu_op_s`).

* **Separação Combinacional vs. Sequencial:**

  * Mantenha processos combinacionais (`process(all)` ou lista de sensibilidade completa) estritamente separados de processos síncronos (`rising_edge(clk)`).

  * Garanta valores padrão (*defaults*) no início de processos combinacionais para evitar a inferência acidental de *latches*.

* **Reset e Enable:**

  * Todo registrador (PC, registradores de pipeline, banco de registradores) deve responder ao sinal `reset` e respeitar o sinal de controle de pausa durante carga assíncrona de memória.

## 5. Boas Práticas de um Bom Programador (Engenharia de Software Aplicada)

Estas diretrizes aplicam-se a todo código produzido (HDL, scripts de automação, geradores de *testvectors*, *assemblers* auxiliares ou *testbenches*):

* **Código Limpo e Legível:**

  * Prefira clareza à esperteza (*clarity over cleverness*). Código é lido muito mais vezes do que é escrito.

  * **Elimine números mágicos:** Use constantes nomeadas (`constant`, `localparam`, `parameter`, `enum`) para opcodes, larguras de barramento, tamanhos de vetor e máscaras de bits.

* **Modularidade e Responsabilidade Única (SRP):**

  * Cada módulo, função ou processo deve ter uma única responsabilidade bem definida e coesa.

  * **DRY (*Don't Repeat Yourself*):** Evite duplicação de lógica. Em HDL, utilize blocos `generate` e componentes parametrizáveis (`generic` / `parameter`) para instanciar estruturas repetitivas (como fatias de somadores ou estágios).

* **Tratamento Explícito de Casos Extremos e Erros:**

  * Nunca deixe estados indefinidos ou caminhos sem cobertura. Em estruturas `case`/`switch`, sempre inclua `when others =>` (VHDL) ou `default:` (Verilog) com valores seguros.

  * Em scripts auxiliares, valide entradas e falhe de forma ruidosa e informativa (*fail fast*), nunca silenciando exceções.

* **Documentação com Propósito:**

  * Comente o **porquê** de decisões de projeto, premissas de temporização ou truques de hardware, e não o **o quê** o código faz linha a linha.

  * Todo arquivo/módulo deve conter um cabeçalho breve descrevendo sua função, autor/grupo e portas principais.

* **Testes Automatizados e Reprodutibilidade:**

  * Toda alteração relevante deve ser acompanhada de testes reproduzíveis (*testvectors* ou *testbenches* auto-verificáveis) antes de ser considerada pronta.

## 6. Boas Práticas para GitHub e Trabalho em Grupo

* **Fluxo de Branches (*Git Flow* simplificado):**

  * Nunca faça *push* ou *commit* diretamente na branch `main` (ou `master`). A `main` deve conter apenas código estável e testado.

  * Crie *branches* descritivas para cada tarefa ou módulo (ex.: `feat/avx-adder`, `fix/hazard-detection`, `docs/relatorio-p1`).

* **Commits Atômicos e Padronizados (*Conventional Commits*):**

  * Faça commits pequenos, focados em uma única mudança lógica.

  * Use prefixos claros nas mensagens: `feat:` (nova funcionalidade), `fix:` (correção de bug), `refactor:` (refatoração sem mudar comportamento), `test:` (testes/testvectors), `docs:` (documentação).

* **Pull Requests (PRs) e Code Review:**

  * Toda integração na `main` deve ser feita via *Pull Request*.

  * Descreva no PR o que foi alterado, quais testes foram executados e se há dependências com outros módulos.

  * Pelo menos um outro integrante do trio deve revisar o PR antes do *merge*, verificando aderência às restrições do projeto (ex.: ausência de blocos prontos de ALU).

* **Higiene do Repositório (`.gitignore` e Estrutura):**

  * Mantenha um `.gitignore` atualizado para nunca versionar arquivos temporários de simulação, logs, cache de compilação ou binários gerados automaticamente.

  * Organize o repositório em pastas claras (ex.: `/src`, `/sim` ou `/testvectors`, `/docs`).

* **Rastreabilidade e Documentação (`README.md` e *Issues*):**

  * Utilize *Issues* do GitHub para dividir tarefas entre os integrantes do trio e registrar bugs encontrados durante a simulação.

  * Mantenha o `README.md` na raiz atualizado com instruções de como abrir o projeto no Digital, rodar os *testvectors* e a lista de integrantes.

## 7. Checklist de Verificação e Documentação

Antes de considerar qualquer código ou circuito concluído, o agente de IA deve:

1. **Verificar interfaces:** Conferir largura de bits, tipos (`std_logic_vector(31 DOWNTO 0)`) e nomes exatos das portas.

2. **Testar casos de borda:**

   * No módulo AVX: testar *overflow* interno de cada elemento (4, 8, 16 bits) garantindo que o *carry* **não** vaze para o elemento vizinho, e testar subtração (`mode_i = '1'`) com complemento de 2 por elemento.

   * Na CPU: testar *hazards* de dados (RAW com *forwarding* e *load-use* com *stall*), *hazards* de controle (*flush* em `beq`, `bne`, `jal`, `jalr`) e pausa durante carga de memória.

3. **Apoiar o Relatório Descritivo:** Sempre documentar as premissas adotadas, a arquitetura dos módulos, a codificação das instruções vetoriais e os sinais exportados para depuração.