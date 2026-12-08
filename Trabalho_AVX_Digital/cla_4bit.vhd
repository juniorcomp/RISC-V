-- =============================================================================
-- Módulo: cla_4bit.vhd
-- Descrição: Fatia somadora Carry-Lookahead (CLA) combinacional de 4 bits.
--            Calcula os carries internos em paralelo (2 níveis lógicos) e exporta
--            os sinais de Propagate (P) e Generate (G) de grupo para unidade CLA
--            hierárquica (estilo 74S181 / 74S182).
-- Projeto: Atividade Prática AVX — EEL580 (Arquitetura de Computadores / UFRJ)
-- Integrantes: Jeson Wen Chen, João Batista Alves Brasil Junior, Paulo Cesar Vaz de Barros
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity cla_4bit is
    port (
        a_i       : in  std_logic_vector(3 downto 0); -- Operando A (4 bits)
        b_i       : in  std_logic_vector(3 downto 0); -- Operando B efetivo (4 bits)
        cin_i     : in  std_logic;                    -- Carry-in da fatia
        s_o       : out std_logic_vector(3 downto 0); -- Soma (4 bits)
        p_group_o : out std_logic;                    -- Group Propagate (P)
        g_group_o : out std_logic;                    -- Group Generate (G)
        cout_o    : out std_logic                     -- Carry-out da fatia
    );
end entity cla_4bit;

architecture rtl of cla_4bit is

    signal p_s       : std_logic_vector(3 downto 0);
    signal g_s       : std_logic_vector(3 downto 0);
    signal c_s       : std_logic_vector(3 downto 0);
    signal p_group_s : std_logic;
    signal g_group_s : std_logic;

begin

    -- Propagate e Generate individuais por bit
    p_s <= a_i xor b_i;
    g_s <= a_i and b_i;

    -- Equações Carry-Lookahead internas (paralelas)
    c_s(0) <= cin_i;
    c_s(1) <= g_s(0) or (p_s(0) and cin_i);
    c_s(2) <= g_s(1) or (p_s(1) and g_s(0)) or (p_s(1) and p_s(0) and cin_i);
    c_s(3) <= g_s(2) or (p_s(2) and g_s(1)) or (p_s(2) and p_s(1) and g_s(0))
              or (p_s(2) and p_s(1) and p_s(0) and cin_i);

    -- Resultado da soma bit a bit
    s_o <= p_s xor c_s;

    -- Group Propagate e Group Generate do bloco de 4 bits
    p_group_s <= p_s(3) and p_s(2) and p_s(1) and p_s(0);
    g_group_s <= g_s(3) or (p_s(3) and g_s(2)) or (p_s(3) and p_s(2) and g_s(1))
                 or (p_s(3) and p_s(2) and p_s(1) and g_s(0));

    p_group_o <= p_group_s;
    g_group_o <= g_group_s;
    cout_o    <= g_group_s or (p_group_s and cin_i);

end architecture rtl;
