-- =============================================================================
-- Módulo: cla_lookahead_unit.vhd
-- Descrição: Unidade Carry-Lookahead (CLA) de 2º nível para 4 grupos de 4 bits
--            (16 bits), inspirada no CI 74S182, com controle vetorial para
--            quebra ou propagação de carry nas fronteiras de 4 e 8 bits.
-- Projeto: Atividade Prática AVX — EEL580 (Arquitetura de Computadores / UFRJ)
-- Integrantes: Jeson Wen Chen, João Batista Alves Brasil Junior, Paulo Cesar Vaz de Barros
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity cla_lookahead_unit is
    port (
        p_i       : in  std_logic_vector(3 downto 0); -- Group Propagates (nibbles 0..3)
        g_i       : in  std_logic_vector(3 downto 0); -- Group Generates  (nibbles 0..3)
        cin_i     : in  std_logic;                    -- Carry-in da metade de 16 bits
        mode_i    : in  std_logic;                    -- '0' = soma, '1' = subtração (cin de novo elemento)
        prop_4_i  : in  std_logic;                    -- '1' propaga entre nibbles (elementos >= 8 bits)
        prop_8_i  : in  std_logic;                    -- '1' propaga entre bytes   (elementos >= 16 bits)
        c_o       : out std_logic_vector(3 downto 0); -- Carry-in calculado para cada um dos 4 nibbles
        p_super_o : out std_logic;                    -- Supergroup Propagate (16 bits)
        g_super_o : out std_logic;                    -- Supergroup Generate  (16 bits)
        cout_o    : out std_logic                     -- Carry-out da metade de 16 bits
    );
end entity cla_lookahead_unit;

architecture rtl of cla_lookahead_unit is

    signal p_super_s : std_logic;
    signal g_super_s : std_logic;

begin

    -- Nibble 0 recebe diretamente o carry-in da metade de 16 bits
    c_o(0) <= cin_i;

    -- Fronteira de 4 bits (nibble 0 -> nibble 1):
    -- Propaga se elemento >= 8 bits; caso contrário injeta mode_i para novo elemento de 4 bits.
    c_o(1) <= (g_i(0) or (p_i(0) and cin_i)) when prop_4_i = '1' else
              mode_i;

    -- Fronteira de 8 bits (nibble 1 -> nibble 2):
    -- Propaga em lookahead se elemento >= 16 bits; caso contrário injeta mode_i (novo elemento de 4 ou 8 bits).
    c_o(2) <= (g_i(1) or (p_i(1) and g_i(0)) or (p_i(1) and p_i(0) and cin_i)) when prop_8_i = '1' else
              mode_i;

    -- Fronteira de 4 bits dentro do byte superior (nibble 2 -> nibble 3):
    -- Em >= 16 bits usa lookahead completo desde cin_i; em 8 bits inicia lookahead local a partir de mode_i;
    -- em 4 bits injeta mode_i diretamente.
    c_o(3) <= (g_i(2) or (p_i(2) and g_i(1)) or (p_i(2) and p_i(1) and g_i(0))
               or (p_i(2) and p_i(1) and p_i(0) and cin_i)) when prop_8_i = '1' else
              (g_i(2) or (p_i(2) and mode_i))               when prop_4_i = '1' else
              mode_i;

    -- Supergroup Propagate e Generate de 16 bits
    p_super_s <= p_i(3) and p_i(2) and p_i(1) and p_i(0);
    g_super_s <= g_i(3) or (p_i(3) and g_i(2)) or (p_i(3) and p_i(2) and g_i(1))
                 or (p_i(3) and p_i(2) and p_i(1) and g_i(0));

    p_super_o <= p_super_s;
    g_super_o <= g_super_s;
    cout_o    <= g_super_s or (p_super_s and cin_i);

end architecture rtl;
