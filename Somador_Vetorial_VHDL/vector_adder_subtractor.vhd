-- #############################################################################
-- # ARQUIVO VHDL ÚNICO E MONOLÍTICO (VERSÃO FINAL CORRIGIDA)                  #
-- # Causa da Correção: A lógica de propagação de carry entre os grupos (PASSO 4)
-- # e dentro dos grupos (PASSO 5) foi reescrita para ser totalmente paralela,
-- # eliminando dependências sequenciais e corrigindo o comportamento vetorial.#
-- #############################################################################

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vector_adder_subtractor is
    port (
        A_i       : in  std_logic_vector(31 downto 0);
        B_i       : in  std_logic_vector(31 downto 0);
        mode_i    : in  std_logic; -- '0' para SOMA, '1' para SUBTRAÇÃO
        vecSize_i : in  std_logic_vector(1 downto 0); -- "00"->4, "01"->8, "10"->16, "11"->32
        S_o       : out std_logic_vector(31 downto 0)
    );
end entity vector_adder_subtractor;

-- Arquitetura foi renomeada para 'rtl' por simplicidade.
architecture rtl of vector_adder_subtractor is

    -- Sinais internos
    signal b_modified : std_logic_vector(31 downto 0);
    signal p_bit      : std_logic_vector(31 downto 0);
    signal g_bit      : std_logic_vector(31 downto 0);
    signal p_group    : std_logic_vector(7 downto 0);
    signal g_group    : std_logic_vector(7 downto 0);
    signal c_group_in : std_logic_vector(7 downto 0);
    signal c_bit_in   : std_logic_vector(31 downto 0);

begin

    -- PASSO 1: Preparar o operando B (Soma/Subtração).
    b_modified <= B_i xor (31 downto 0 => mode_i);

    -- PASSO 2: Calcular os sinais Propagate (p) e Generate (g) para cada bit.
    p_bit <= A_i xor b_modified;
    g_bit <= A_i and b_modified;


    -- PASSO 3: Calcular os sinais P e G para cada GRUPO de 4 bits (Lógica paralela).
    G_GROUP_LOGIC : for i in 0 to 7 generate
        constant slice : integer := i * 4;
    begin
        p_group(i) <= p_bit(slice + 3) and p_bit(slice + 2) and p_bit(slice + 1) and p_bit(slice + 0);
        g_group(i) <= g_bit(slice + 3) or
                      (p_bit(slice + 3) and g_bit(slice + 2)) or
                      (p_bit(slice + 3) and p_bit(slice + 2) and g_bit(slice + 1)) or
                      (p_bit(slice + 3) and p_bit(slice + 2) and p_bit(slice + 1) and g_bit(slice + 0));
    end generate G_GROUP_LOGIC;


    -- PASSO 4: Lógica de Lookahead principal (entre grupos), totalmente paralela e corrigida.
    P_CARRY_LOGIC : process(g_group, p_group, mode_i, vecSize_i)
        -- Variáveis para pré-calcular toda a cadeia de carry de 32 bits
        variable c : std_logic_vector(7 downto 0);
    begin
        c_group_in <= (others => '0');

        -- Pré-cálculo da cadeia de carry para o primeiro bloco de 16 bits
        c(0) := g_group(0) or (p_group(0) and mode_i);
        c(1) := g_group(1) or (p_group(1) and g_group(0)) or (p_group(1) and p_group(0) and mode_i);
        c(2) := g_group(2) or (p_group(2) and g_group(1)) or (p_group(2) and p_group(1) and g_group(0)) or (p_group(2) and p_group(1) and p_group(0) and mode_i);
        c(3) := g_group(3) or (p_group(3) and g_group(2)) or (p_group(3) and p_group(2) and g_group(1)) or (p_group(3) and p_group(2) and p_group(1) and g_group(0)) or (p_group(3) and p_group(2) and p_group(1) and p_group(0) and mode_i);

        -- Pré-cálculo da cadeia de carry para o segundo bloco de 16 bits (depende do primeiro)
        c(4) := g_group(4) or (p_group(4) and c(3));
        c(5) := g_group(5) or (p_group(5) and g_group(4)) or (p_group(5) and p_group(4) and c(3));
        c(6) := g_group(6) or (p_group(6) and g_group(5)) or (p_group(6) and p_group(5) and g_group(4)) or (p_group(6) and p_group(5) and p_group(4) and c(3));
        c(7) := g_group(7) or (p_group(7) and g_group(6)) or (p_group(7) and p_group(6) and g_group(5)) or (p_group(7) and p_group(6) and p_group(5) and g_group(4)) or (p_group(7) and p_group(6) and p_group(5) and p_group(4) and c(3));

        -- O case agora age como um multiplexador, selecionando os carries corretos
        -- ou reiniciando a cadeia para operações vetoriais.
        c_group_in(0) <= mode_i;

        case vecSize_i is
            when "11" => -- Operação única de 32 bits (usa a cadeia completa pré-calculada)
                c_group_in(1) <= c(0); c_group_in(2) <= c(1); c_group_in(3) <= c(2);
                c_group_in(4) <= c(3); c_group_in(5) <= c(4); c_group_in(6) <= c(5); c_group_in(7) <= c(6);

            when "10" => -- Duas operações de 16 bits
                c_group_in(1) <= c(0); c_group_in(2) <= c(1); c_group_in(3) <= c(2);
                c_group_in(4) <= mode_i; -- Reinicia a cadeia
                c_group_in(5) <= g_group(4) or (p_group(4) and mode_i);
                c_group_in(6) <= g_group(5) or (p_group(5) and g_group(4)) or (p_group(5) and p_group(4) and mode_i);
                c_group_in(7) <= g_group(6) or (p_group(6) and g_group(5)) or (p_group(6) and p_group(5) and g_group(4)) or (p_group(6) and p_group(5) and p_group(4) and mode_i);

            when "01" => -- Quatro operações de 8 bits
                c_group_in(1) <= c(0);
                c_group_in(2) <= mode_i; -- Reinicia
                c_group_in(3) <= g_group(2) or (p_group(2) and mode_i);
                c_group_in(4) <= mode_i; -- Reinicia
                c_group_in(5) <= g_group(4) or (p_group(4) and mode_i);
                c_group_in(6) <= mode_i; -- Reinicia
                c_group_in(7) <= g_group(6) or (p_group(6) and mode_i);

            when "00" => -- Oito operações de 4 bits
                c_group_in(1) <= mode_i; c_group_in(2) <= mode_i; c_group_in(3) <= mode_i;
                c_group_in(4) <= mode_i; c_group_in(5) <= mode_i; c_group_in(6) <= mode_i; c_group_in(7) <= mode_i;

            when others => c_group_in <= (others => '0');
        end case;
    end process P_CARRY_LOGIC;


    -- PASSO 5: Propagar os carries DENTRO de cada grupo (lógica CLA paralela).
    G_BIT_CARRRIES : for i in 0 to 7 generate
        constant slice : integer := i * 4;
    begin
        c_bit_in(slice + 0) <= c_group_in(i);

        c_bit_in(slice + 1) <= g_bit(slice + 0) or
                              (p_bit(slice + 0) and c_group_in(i));

        c_bit_in(slice + 2) <= g_bit(slice + 1) or
                              (p_bit(slice + 1) and g_bit(slice + 0)) or
                              (p_bit(slice + 1) and p_bit(slice + 0) and c_group_in(i));

        c_bit_in(slice + 3) <= g_bit(slice + 2) or
                              (p_bit(slice + 2) and g_bit(slice + 1)) or
                              (p_bit(slice + 2) and p_bit(slice + 1) and g_bit(slice + 0)) or
                              (p_bit(slice + 2) and p_bit(slice + 1) and p_bit(slice + 0) and c_group_in(i));
    end generate G_BIT_CARRRIES;


    -- PASSO 6: Calcular a soma final para cada bit.
    S_o <= p_bit xor c_bit_in;

end architecture rtl;