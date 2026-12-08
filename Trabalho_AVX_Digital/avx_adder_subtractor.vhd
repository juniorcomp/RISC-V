-- =============================================================================
-- Módulo: avx_adder_subtractor.vhd
-- Descrição: Entidade top-level obrigatória para testvectors no Digital
--            (Atividade Prática AVX). Encapsula avx_adder_core expondo apenas
--            as portas especificadas no enunciado (A_i, B_i, mode_i, vecSize_i, S_o).
-- Projeto: Atividade Prática AVX — EEL580 (Arquitetura de Computadores / UFRJ)
-- Integrantes: Jeson Wen Chen, João Batista Alves Brasil Junior, Paulo Cesar Vaz de Barros
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity avx_adder_subtractor is
    port (
        A_i       : in  std_logic_vector(31 DOWNTO 0); -- Operando A de 32 bits
        B_i       : in  std_logic_vector(31 DOWNTO 0); -- Operando B de 32 bits
        mode_i    : in  std_logic;                     -- '0' = Soma, '1' = Subtração
        vecSize_i : in  std_logic_vector(1 DOWNTO 0);  -- 00=4b, 01=8b, 10=16b, 11=32b
        S_o       : out std_logic_vector(31 DOWNTO 0)  -- Resultado de 32 bits
    );
end entity avx_adder_subtractor;

architecture rtl of avx_adder_subtractor is

    component avx_adder_core is
        port (
            A_i           : in  std_logic_vector(31 downto 0);
            B_i           : in  std_logic_vector(31 downto 0);
            mode_i        : in  std_logic;
            vecSize_i     : in  std_logic_vector(1 downto 0);
            S_o           : out std_logic_vector(31 downto 0);
            nibble_cin_o  : out std_logic_vector(7 downto 0);
            nibble_cout_o : out std_logic_vector(7 downto 0);
            p_group_o     : out std_logic_vector(7 downto 0);
            g_group_o     : out std_logic_vector(7 downto 0);
            prop_ctrl_o   : out std_logic_vector(2 downto 0)
        );
    end component avx_adder_core;

begin

    U_CORE : avx_adder_core
        port map (
            A_i           => A_i,
            B_i           => B_i,
            mode_i        => mode_i,
            vecSize_i     => vecSize_i,
            S_o           => S_o,
            nibble_cin_o  => open,
            nibble_cout_o => open,
            p_group_o     => open,
            g_group_o     => open,
            prop_ctrl_o   => open
        );

end architecture rtl;
