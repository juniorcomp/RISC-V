-- =============================================================================
-- Módulo: avx_adder_core.vhd
-- Descrição: Núcleo combinacional de somador/subtrator vetorial de 32 bits
--            com Carry-Lookahead hierárquico de 2 níveis (8 fatias CLA de 4 bits
--            + 2 unidades CLA de 16 bits). Suporta elementos de 4, 8, 16 e 32 bits
--            e exporta sinais internos de carry, P/G e controle para depuração.
-- Projeto: Atividade Prática AVX — EEL580 (Arquitetura de Computadores / UFRJ)
-- Integrantes: Jeson Wen Chen, João Batista Alves Brasil Junior, Paulo Cesar Vaz de Barros
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity avx_adder_core is
    port (
        A_i           : in  std_logic_vector(31 downto 0); -- Operando A de 32 bits
        B_i           : in  std_logic_vector(31 downto 0); -- Operando B de 32 bits
        mode_i        : in  std_logic;                     -- '0' = Soma, '1' = Subtração
        vecSize_i     : in  std_logic_vector(1 downto 0);  -- "00"=4b, "01"=8b, "10"=16b, "11"=32b
        S_o           : out std_logic_vector(31 downto 0); -- Resultado vetorial de 32 bits
        -- Portas de observabilidade para depuração
        nibble_cin_o  : out std_logic_vector(7 downto 0);  -- Carry-in aplicado a cada nibble
        nibble_cout_o : out std_logic_vector(7 downto 0);  -- Carry-out gerado por cada nibble
        p_group_o     : out std_logic_vector(7 downto 0);  -- Group Propagate de cada nibble
        g_group_o     : out std_logic_vector(7 downto 0);  -- Group Generate de cada nibble
        prop_ctrl_o   : out std_logic_vector(2 downto 0)   -- [2]=prop_16, [1]=prop_8, [0]=prop_4
    );
end entity avx_adder_core;

architecture rtl of avx_adder_core is

    component cla_4bit is
        port (
            a_i       : in  std_logic_vector(3 downto 0);
            b_i       : in  std_logic_vector(3 downto 0);
            cin_i     : in  std_logic;
            s_o       : out std_logic_vector(3 downto 0);
            p_group_o : out std_logic;
            g_group_o : out std_logic;
            cout_o    : out std_logic
        );
    end component cla_4bit;

    component cla_lookahead_unit is
        port (
            p_i       : in  std_logic_vector(3 downto 0);
            g_i       : in  std_logic_vector(3 downto 0);
            cin_i     : in  std_logic;
            mode_i    : in  std_logic;
            prop_4_i  : in  std_logic;
            prop_8_i  : in  std_logic;
            c_o       : out std_logic_vector(3 downto 0);
            p_super_o : out std_logic;
            g_super_o : out std_logic;
            cout_o    : out std_logic
        );
    end component cla_lookahead_unit;

    -- B efetivo (invertido bit a bit quando mode_i = '1' para complemento de 2 por elemento)
    signal b_eff_s       : std_logic_vector(31 downto 0);

    -- Sinais de controle de propagação entre fronteiras de elementos
    signal prop_4_s      : std_logic;
    signal prop_8_s      : std_logic;
    signal prop_16_s     : std_logic;

    -- Sinais entre as 8 fatias CLA de 4 bits e as 2 unidades lookahead de 16 bits
    signal p_group_s     : std_logic_vector(7 downto 0);
    signal g_group_s     : std_logic_vector(7 downto 0);
    signal nibble_cin_s  : std_logic_vector(7 downto 0);
    signal nibble_cout_s : std_logic_vector(7 downto 0);

    -- Interconexão entre metade baixa (bits 15..0) e metade alta (bits 31..16)
    signal cout_low_s    : std_logic;
    signal cin_high_s    : std_logic;

begin

    -- Complemento de 1 em B quando em modo subtração; o '+1' por elemento vem do cin = mode_i
    GEN_B_INV : for i in 0 to 31 generate
        b_eff_s(i) <= B_i(i) xor mode_i;
    end generate GEN_B_INV;

    -- Decodificação de quebra/propagação de carry nas fronteiras:
    -- vecSize_i = "00" (4b)  -> prop = (0,0,0)
    -- vecSize_i = "01" (8b)  -> prop = (0,0,1)
    -- vecSize_i = "10" (16b) -> prop = (0,1,1)
    -- vecSize_i = "11" (32b) -> prop = (1,1,1)
    prop_4_s  <= vecSize_i(1) or vecSize_i(0);
    prop_8_s  <= vecSize_i(1);
    prop_16_s <= vecSize_i(1) and vecSize_i(0);

    -- Instanciação das 8 fatias CLA de 4 bits
    GEN_NIBBLES : for i in 0 to 7 generate
        U_CLA4 : cla_4bit
            port map (
                a_i       => A_i((i * 4) + 3 downto i * 4),
                b_i       => b_eff_s((i * 4) + 3 downto i * 4),
                cin_i     => nibble_cin_s(i),
                s_o       => S_o((i * 4) + 3 downto i * 4),
                p_group_o => p_group_s(i),
                g_group_o => g_group_s(i),
                cout_o    => nibble_cout_s(i)
            );
    end generate GEN_NIBBLES;

    -- Unidade Carry-Lookahead da metade inferior (bits 15..0)
    U_LOOKAHEAD_LOW : cla_lookahead_unit
        port map (
            p_i       => p_group_s(3 downto 0),
            g_i       => g_group_s(3 downto 0),
            cin_i     => mode_i,
            mode_i    => mode_i,
            prop_4_i  => prop_4_s,
            prop_8_i  => prop_8_s,
            c_o       => nibble_cin_s(3 downto 0),
            p_super_o => open,
            g_super_o => open,
            cout_o    => cout_low_s
        );

    -- Fronteira de 16 bits (nibble 3 -> nibble 4):
    -- Propaga somente quando vecSize_i = "11" (32 bits); caso contrário injeta mode_i.
    cin_high_s <= cout_low_s when prop_16_s = '1' else mode_i;

    -- Unidade Carry-Lookahead da metade superior (bits 31..16)
    U_LOOKAHEAD_HIGH : cla_lookahead_unit
        port map (
            p_i       => p_group_s(7 downto 4),
            g_i       => g_group_s(7 downto 4),
            cin_i     => cin_high_s,
            mode_i    => mode_i,
            prop_4_i  => prop_4_s,
            prop_8_i  => prop_8_s,
            c_o       => nibble_cin_s(7 downto 4),
            p_super_o => open,
            g_super_o => open,
            cout_o    => open
        );

    -- Exportação de sinais internos de depuração
    nibble_cin_o  <= nibble_cin_s;
    nibble_cout_o <= nibble_cout_s;
    p_group_o     <= p_group_s;
    g_group_o     <= g_group_s;
    prop_ctrl_o   <= prop_16_s & prop_8_s & prop_4_s;

end architecture rtl;
