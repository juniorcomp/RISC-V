-- =============================================================================
-- Testbench: tb_avx_adder.vhd
-- Descrição: Testbench autoverificável em VHDL-2008 para o somador/subtrator
--            vetorial combinacional de 32 bits (avx_adder_subtractor e
--            avx_adder_core). Valida soma, subtração (complemento de 2 por
--            elemento), isolamento de carry/borrow nas fronteiras de 4, 8, 16 e
--            32 bits e os sinais internos de depuração (nibble_cin_o / nibble_cout_o).
-- Projeto: Atividade Prática AVX — EEL580 (Arquitetura de Computadores / UFRJ)
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity tb_avx_adder is
end entity tb_avx_adder;

architecture sim of tb_avx_adder is

    component avx_adder_subtractor is
        port (
            A_i       : in  std_logic_vector(31 DOWNTO 0);
            B_i       : in  std_logic_vector(31 DOWNTO 0);
            mode_i    : in  std_logic;
            vecSize_i : in  std_logic_vector(1 DOWNTO 0);
            S_o       : out std_logic_vector(31 DOWNTO 0)
        );
    end component avx_adder_subtractor;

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

    signal a_s           : std_logic_vector(31 downto 0) := (others => '0');
    signal b_s           : std_logic_vector(31 downto 0) := (others => '0');
    signal mode_s        : std_logic := '0';
    signal vec_size_s    : std_logic_vector(1 downto 0) := "00";
    signal s_top_s       : std_logic_vector(31 downto 0);
    signal s_core_s      : std_logic_vector(31 downto 0);
    signal nibble_cin_s  : std_logic_vector(7 downto 0);
    signal nibble_cout_s : std_logic_vector(7 downto 0);
    signal p_group_s     : std_logic_vector(7 downto 0);
    signal g_group_s     : std_logic_vector(7 downto 0);
    signal prop_ctrl_s   : std_logic_vector(2 downto 0);

begin

    DUT_TOP : avx_adder_subtractor
        port map (
            A_i       => a_s,
            B_i       => b_s,
            mode_i    => mode_s,
            vecSize_i => vec_size_s,
            S_o       => s_top_s
        );

    DUT_CORE : avx_adder_core
        port map (
            A_i           => a_s,
            B_i           => b_s,
            mode_i        => mode_s,
            vecSize_i     => vec_size_s,
            S_o           => s_core_s,
            nibble_cin_o  => nibble_cin_s,
            nibble_cout_o => nibble_cout_s,
            p_group_o     => p_group_s,
            g_group_o     => g_group_s,
            prop_ctrl_o   => prop_ctrl_s
        );

    P_STIM : process

        procedure check_case(
            constant a_v        : in std_logic_vector(31 downto 0);
            constant b_v        : in std_logic_vector(31 downto 0);
            constant mode_v     : in std_logic;
            constant vec_size_v : in std_logic_vector(1 downto 0);
            constant exp_s_v    : in std_logic_vector(31 downto 0);
            constant label_v    : in string
        ) is
        begin
            a_s        <= a_v;
            b_s        <= b_v;
            mode_s     <= mode_v;
            vec_size_s <= vec_size_v;
            wait for 10 ns;

            assert s_top_s = exp_s_v
                report "FALHA [TOP] em " & label_v &
                       ": obtido=0x" & to_hstring(s_top_s) &
                       " esperado=0x" & to_hstring(exp_s_v)
                severity failure;

            assert s_core_s = exp_s_v
                report "FALHA [CORE] em " & label_v &
                       ": obtido=0x" & to_hstring(s_core_s) &
                       " esperado=0x" & to_hstring(exp_s_v)
                severity failure;
        end procedure check_case;

    begin
        -- 1. Isolamento de carry na fronteira (0xFFFFFFFF + 0x00000001)
        check_case(x"FFFFFFFF", x"00000001", '0', "00", x"FFFFFFF0", "4b overflow lane0");
        assert nibble_cout_s(0) = '1' and nibble_cin_s(1) = '0'
            report "FALHA: carry vazou do nibble 0 para 1 em modo 4 bits"
            severity failure;

        check_case(x"FFFFFFFF", x"00000001", '0', "01", x"FFFFFF00", "8b overflow lane0");
        assert nibble_cout_s(1) = '1' and nibble_cin_s(2) = '0'
            report "FALHA: carry vazou do byte 0 para 1 em modo 8 bits"
            severity failure;

        check_case(x"FFFFFFFF", x"00000001", '0', "10", x"FFFF0000", "16b overflow lane0");
        assert nibble_cout_s(3) = '1' and nibble_cin_s(4) = '0'
            report "FALHA: carry vazou da halfword 0 para 1 em modo 16 bits"
            severity failure;

        check_case(x"FFFFFFFF", x"00000001", '0', "11", x"00000000", "32b overflow total");
        assert nibble_cin_s = "11111110" and prop_ctrl_s = "111"
            report "FALHA: propagacao de carry incorreta em modo 32 bits"
            severity failure;

        -- 2. Carry alternado e overflow simultâneo em todas as lanes
        check_case(x"F0F0F0F0", x"10101010", '0', "00", x"00000000", "4b carry alternado");
        check_case(x"FFFFFFFF", x"11111111", '0', "00", x"00000000", "4b overflow todas lanes");
        check_case(x"F0F0F0F0", x"10101010", '0', "01", x"00000000", "8b carry alternado");
        check_case(x"FFFFFFFF", x"11111111", '0', "01", x"10101010", "8b overflow todas lanes");
        check_case(x"F0F0F0F0", x"10101010", '0', "10", x"01000100", "16b carry alternado");
        check_case(x"FFFFFFFF", x"11111111", '0', "10", x"11101110", "16b overflow todas lanes");
        check_case(x"F0F0F0F0", x"10101010", '0', "11", x"01010100", "32b carry alternado");
        check_case(x"FFFFFFFF", x"11111111", '0', "11", x"11111110", "32b overflow todas lanes");

        -- 3. Subtração e borrow isolado nas fronteiras
        check_case(x"00000000", x"00000001", '1', "00", x"0000000F", "4b borrow lane0");
        check_case(x"00000000", x"11111111", '1', "00", x"FFFFFFFF", "4b borrow todas lanes");
        check_case(x"00000000", x"00000001", '1', "01", x"000000FF", "8b borrow lane0");
        check_case(x"00000000", x"11111111", '1', "01", x"EFEFEFEF", "8b borrow todas lanes");
        check_case(x"00000000", x"00000001", '1', "10", x"0000FFFF", "16b borrow lane0");
        check_case(x"00000000", x"11111111", '1', "10", x"EEEFEEEF", "16b borrow todas lanes");
        check_case(x"00000000", x"00000001", '1', "11", x"FFFFFFFF", "32b borrow lane0");
        check_case(x"00000000", x"11111111", '1', "11", x"EEEEEEEF", "32b borrow todas lanes");

        -- 4. Casos gerais e limites signed/unsigned por largura
        check_case(x"12345678", x"11111111", '0', "00", x"23456789", "4b soma simples");
        check_case(x"FEDCBA98", x"12345678", '0', "00", x"00000000", "4b overflow isolado");
        check_case(x"88888888", x"88888888", '0', "00", x"00000000", "4b -8 + -8");
        check_case(x"01234567", x"11111111", '1', "00", x"F0123456", "4b sub borrow");
        check_case(x"76543210", x"76543210", '1', "00", x"00000000", "4b A - A");

        check_case(x"FF01FE02", x"01010202", '0', "01", x"00020004", "8b overflow bytes 3 e 1");
        check_case(x"7F80FF00", x"01800101", '0', "01", x"80000001", "8b limites signed");
        check_case(x"00100020", x"01050110", '1', "01", x"FF0BFF10", "8b borrow bytes");
        check_case(x"807F0001", x"01FF0102", '1', "01", x"7F80FFFF", "8b sub cruzada");

        check_case(x"FFFF0001", x"0001FFFF", '0', "10", x"00000000", "16b overflow halfwords");
        check_case(x"7FFF8000", x"00018000", '0', "10", x"80000000", "16b limites signed");
        check_case(x"00001234", x"00015678", '1', "10", x"FFFFBBBC", "16b borrow halfwords");
        check_case(x"80000000", x"00010001", '1', "10", x"7FFFFFFF", "16b underflow");

        check_case(x"0000FFFF", x"00000001", '0', "11", x"00010000", "32b carry bit 15->16");
        check_case(x"7FFFFFFF", x"00000001", '0', "11", x"80000000", "32b INT_MAX + 1");
        check_case(x"12345678", x"9ABCDEF0", '0', "11", x"ACF13568", "32b soma geral");
        check_case(x"80000000", x"00000001", '1', "11", x"7FFFFFFF", "32b INT_MIN - 1");
        check_case(x"00010000", x"00000001", '1', "11", x"0000FFFF", "32b borrow bit 16->15");
        check_case(x"CAFEBABE", x"CAFEBABE", '1', "11", x"00000000", "32b A - A");

        check_case(x"00000000", x"00000000", '0', "11", x"00000000", "zeros soma");
        check_case(x"00000000", x"00000000", '1', "00", x"00000000", "zeros sub");

        report "PASS_AVX_ADDER: todos os 41 casos vetoriais (4/8/16/32 bits) e checagens de isolamento passaram."
            severity note;
        wait;
    end process P_STIM;

end architecture sim;
