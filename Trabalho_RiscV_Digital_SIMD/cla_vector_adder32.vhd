-- =============================================================================
-- Somador/Subtrator Vetorial CLA Hierarquico de 32 bits (baseado na AP AVX)
-- Arquitetura Carry-Lookahead de 2 niveis (8 grupos de 4 bits, estilo 74S182)
-- Opera sobre elementos empacotados de 4, 8, 16 ou 32 bits via vecSize_i,
-- reiniciando a cadeia de carry com mode_i nas fronteiras de cada elemento.
-- Exporta S_o, carry_o e overflow_o para observabilidade em ADD e SUB.
-- Nota: nos modos subpalavra (4/8/16 bits), carry_o e overflow_o refletem o
-- subelemento mais significativo da lane (bit 31 / grupo 7).
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity cla_vector_adder32 is
    port (
        A_i        : in  std_logic_vector(31 downto 0);
        B_i        : in  std_logic_vector(31 downto 0);
        mode_i     : in  std_logic;                      -- '0' = ADD, '1' = SUB
        vecSize_i  : in  std_logic_vector(1 downto 0);   -- "00"=4b, "01"=8b, "10"=16b, "11"=32b
        S_o        : out std_logic_vector(31 downto 0);
        carry_o    : out std_logic;
        overflow_o : out std_logic
    );
end entity cla_vector_adder32;

architecture rtl of cla_vector_adder32 is

    constant VEC_4B  : std_logic_vector(1 downto 0) := "00";
    constant VEC_8B  : std_logic_vector(1 downto 0) := "01";
    constant VEC_16B : std_logic_vector(1 downto 0) := "10";
    constant VEC_32B : std_logic_vector(1 downto 0) := "11";

    signal b_modified : std_logic_vector(31 downto 0);
    signal p_bit      : std_logic_vector(31 downto 0);
    signal g_bit      : std_logic_vector(31 downto 0);
    signal p_group    : std_logic_vector(7 downto 0);
    signal g_group    : std_logic_vector(7 downto 0);
    signal c_group_in : std_logic_vector(7 downto 0);
    signal c_bit_in   : std_logic_vector(31 downto 0);
    signal c_out_31   : std_logic;

begin

    -- PASSO 1: Preparar o operando B (inversao bit a bit para subtracao em C2)
    b_modified <= B_i xor (31 downto 0 => mode_i);

    -- PASSO 2: Gerar Propagate (p) e Generate (g) bit a bit
    p_bit <= A_i xor b_modified;
    g_bit <= A_i and b_modified;

    -- PASSO 3: Calcular P e G para cada grupo de 4 bits em paralelo
    G_GROUP_LOGIC : for i in 0 to 7 generate
        constant slice : integer := i * 4;
    begin
        p_group(i) <= p_bit(slice + 3) and p_bit(slice + 2) and
                      p_bit(slice + 1) and p_bit(slice + 0);
        g_group(i) <= g_bit(slice + 3) or
                      (p_bit(slice + 3) and g_bit(slice + 2)) or
                      (p_bit(slice + 3) and p_bit(slice + 2) and g_bit(slice + 1)) or
                      (p_bit(slice + 3) and p_bit(slice + 2) and p_bit(slice + 1) and g_bit(slice + 0));
    end generate G_GROUP_LOGIC;

    -- PASSO 4: CLA entre grupos com quebra controlada de carry por vecSize_i
    P_CARRY_LOGIC : process(g_group, p_group, mode_i, vecSize_i)
        variable c : std_logic_vector(6 downto 0);
    begin
        c_group_in <= (others => '0');

        -- Pre-calculo da cadeia CLA para os primeiros 16 bits (grupos 0..3)
        c(0) := g_group(0) or (p_group(0) and mode_i);
        c(1) := g_group(1) or (p_group(1) and g_group(0)) or
                (p_group(1) and p_group(0) and mode_i);
        c(2) := g_group(2) or (p_group(2) and g_group(1)) or
                (p_group(2) and p_group(1) and g_group(0)) or
                (p_group(2) and p_group(1) and p_group(0) and mode_i);
        c(3) := g_group(3) or (p_group(3) and g_group(2)) or
                (p_group(3) and p_group(2) and g_group(1)) or
                (p_group(3) and p_group(2) and p_group(1) and g_group(0)) or
                (p_group(3) and p_group(2) and p_group(1) and p_group(0) and mode_i);

        -- Pre-calculo da cadeia CLA para os grupos 4..6 (c(3) alimenta o grupo 4 em 32b)
        c(4) := g_group(4) or (p_group(4) and c(3));
        c(5) := g_group(5) or (p_group(5) and g_group(4)) or
                (p_group(5) and p_group(4) and c(3));
        c(6) := g_group(6) or (p_group(6) and g_group(5)) or
                (p_group(6) and p_group(5) and g_group(4)) or
                (p_group(6) and p_group(5) and p_group(4) and c(3));

        c_group_in(0) <= mode_i;

        case vecSize_i is
            when VEC_32B => -- 1 elemento de 32 bits
                c_group_in(1) <= c(0);
                c_group_in(2) <= c(1);
                c_group_in(3) <= c(2);
                c_group_in(4) <= c(3);
                c_group_in(5) <= c(4);
                c_group_in(6) <= c(5);
                c_group_in(7) <= c(6);

            when VEC_16B => -- 2 elementos de 16 bits
                c_group_in(1) <= c(0);
                c_group_in(2) <= c(1);
                c_group_in(3) <= c(2);
                c_group_in(4) <= mode_i;
                c_group_in(5) <= g_group(4) or (p_group(4) and mode_i);
                c_group_in(6) <= g_group(5) or (p_group(5) and g_group(4)) or
                                 (p_group(5) and p_group(4) and mode_i);
                c_group_in(7) <= g_group(6) or (p_group(6) and g_group(5)) or
                                 (p_group(6) and p_group(5) and g_group(4)) or
                                 (p_group(6) and p_group(5) and p_group(4) and mode_i);

            when VEC_8B => -- 4 elementos de 8 bits
                c_group_in(1) <= c(0);
                c_group_in(2) <= mode_i;
                c_group_in(3) <= g_group(2) or (p_group(2) and mode_i);
                c_group_in(4) <= mode_i;
                c_group_in(5) <= g_group(4) or (p_group(4) and mode_i);
                c_group_in(6) <= mode_i;
                c_group_in(7) <= g_group(6) or (p_group(6) and mode_i);

            when VEC_4B => -- 8 elementos de 4 bits
                c_group_in(1) <= mode_i;
                c_group_in(2) <= mode_i;
                c_group_in(3) <= mode_i;
                c_group_in(4) <= mode_i;
                c_group_in(5) <= mode_i;
                c_group_in(6) <= mode_i;
                c_group_in(7) <= mode_i;

            when others =>
                c_group_in <= (others => '0');
        end case;
    end process P_CARRY_LOGIC;

    -- PASSO 5: Expansao CLA intra-grupo (4 bits por grupo)
    G_BIT_CARRIES : for i in 0 to 7 generate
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
    end generate G_BIT_CARRIES;

    -- PASSO 6: Soma final e flags de debug (validas em ADD e SUB)
    -- Em modos subpalavra (4/8/16 bits), carry_o e overflow_o reportam o
    -- subelemento mais significativo da lane (bit 31 / grupo 7).
    S_o        <= p_bit xor c_bit_in;
    c_out_31   <= g_bit(31) or (p_bit(31) and c_bit_in(31));
    carry_o    <= c_out_31;
    overflow_o <= c_out_31 xor c_bit_in(31);

end architecture rtl;
