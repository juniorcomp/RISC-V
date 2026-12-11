-- =============================================================================
-- Vector ALU para CPU RISC-V com extensao vetorial (alinhada a AP AVX)
-- 4 lanes de 32 bits (128 bits) operando sobre subpalavras de 4, 8, 16 ou 32 bits
-- Usa 4 nucleos cla_vector_adder32 (CLA hierarquico) e shifts isolados por largura
-- Suporta: VADD, VSUB, VSLL, VSRL
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vector_alu is
    port (
        va_i        : in  std_logic_vector(127 downto 0);  -- Operando vetorial A
        vb_i        : in  std_logic_vector(127 downto 0);  -- Operando vetorial B
        valu_ctrl_i : in  std_logic_vector(3 downto 0);    -- Controle da operacao
        vec_size_i  : in  std_logic_vector(1 downto 0);    -- "00"=4b, "01"=8b, "10"=16b, "11"=32b
        vresult_o   : out std_logic_vector(127 downto 0);  -- Resultado vetorial
        -- Debug outputs para cada lane (para aferir estados internos)
        vcarry_o    : out std_logic_vector(3 downto 0);    -- Carry/borrow de cada lane
        voverflow_o : out std_logic_vector(3 downto 0)     -- Overflow com sinal de cada lane
    );
end entity vector_alu;

architecture rtl of vector_alu is

    -- Constantes para operacoes da ALU vetorial
    constant VALU_ADD : std_logic_vector(3 downto 0) := "0000";
    constant VALU_SUB : std_logic_vector(3 downto 0) := "0001";
    constant VALU_SLL : std_logic_vector(3 downto 0) := "0101";
    constant VALU_SRL : std_logic_vector(3 downto 0) := "0110";

    -- Larguras de subpalavra
    constant VEC_4B  : std_logic_vector(1 downto 0) := "00";
    constant VEC_8B  : std_logic_vector(1 downto 0) := "01";
    constant VEC_16B : std_logic_vector(1 downto 0) := "10";
    constant VEC_32B : std_logic_vector(1 downto 0) := "11";

    signal add_sub_mode : std_logic;

begin

    -- '0' = soma, '1' = subtracao no nucleo CLA
    add_sub_mode <= '1' when valu_ctrl_i = VALU_SUB else '0';

    G_LANES : for lane in 0 to 3 generate
        constant base_bit : integer := lane * 32;
        signal a_l      : std_logic_vector(31 downto 0);
        signal b_l      : std_logic_vector(31 downto 0);
        signal addsub_l : std_logic_vector(31 downto 0);
        signal sll_l    : std_logic_vector(31 downto 0);
        signal srl_l    : std_logic_vector(31 downto 0);
        signal r_l      : std_logic_vector(31 downto 0);
        signal c_l      : std_logic;
        signal ovf_l    : std_logic;
    begin
        a_l <= va_i(base_bit + 31 downto base_bit);
        b_l <= vb_i(base_bit + 31 downto base_bit);

        -- Nucleo CLA hierarquico (reaproveita arquitetura da AP AVX)
        U_CLA32 : entity work.cla_vector_adder32
            port map (
                A_i        => a_l,
                B_i        => b_l,
                mode_i     => add_sub_mode,
                vecSize_i  => vec_size_i,
                S_o        => addsub_l,
                carry_o    => c_l,
                overflow_o => ovf_l
            );

        -- Deslocamentos logicos isolados por fronteira de subpalavra (4, 8, 16, 32 bits)
        P_SUBWORD_SHIFT : process(a_l, b_l, vec_size_i)
            variable lo    : integer;
            variable hi    : integer;
            variable shamt : integer;
        begin
            sll_l <= (others => '0');
            srl_l <= (others => '0');

            case vec_size_i is
                when VEC_4B =>
                    for e in 0 to 7 loop
                        lo := e * 4;
                        hi := lo + 3;
                        shamt := to_integer(unsigned(b_l(lo + 1 downto lo)));
                        sll_l(hi downto lo) <= std_logic_vector(shift_left(unsigned(a_l(hi downto lo)), shamt));
                        srl_l(hi downto lo) <= std_logic_vector(shift_right(unsigned(a_l(hi downto lo)), shamt));
                    end loop;

                when VEC_8B =>
                    for e in 0 to 3 loop
                        lo := e * 8;
                        hi := lo + 7;
                        shamt := to_integer(unsigned(b_l(lo + 2 downto lo)));
                        sll_l(hi downto lo) <= std_logic_vector(shift_left(unsigned(a_l(hi downto lo)), shamt));
                        srl_l(hi downto lo) <= std_logic_vector(shift_right(unsigned(a_l(hi downto lo)), shamt));
                    end loop;

                when VEC_16B =>
                    for e in 0 to 1 loop
                        lo := e * 16;
                        hi := lo + 15;
                        shamt := to_integer(unsigned(b_l(lo + 3 downto lo)));
                        sll_l(hi downto lo) <= std_logic_vector(shift_left(unsigned(a_l(hi downto lo)), shamt));
                        srl_l(hi downto lo) <= std_logic_vector(shift_right(unsigned(a_l(hi downto lo)), shamt));
                    end loop;

                when VEC_32B =>
                    shamt := to_integer(unsigned(b_l(4 downto 0)));
                    sll_l <= std_logic_vector(shift_left(unsigned(a_l), shamt));
                    srl_l <= std_logic_vector(shift_right(unsigned(a_l), shamt));

                when others =>
                    sll_l <= (others => '0');
                    srl_l <= (others => '0');
            end case;
        end process P_SUBWORD_SHIFT;

        -- Multiplexacao final da lane
        P_LANE_MUX : process(valu_ctrl_i, addsub_l, sll_l, srl_l)
        begin
            case valu_ctrl_i is
                when VALU_ADD | VALU_SUB =>
                    r_l <= addsub_l;
                when VALU_SLL =>
                    r_l <= sll_l;
                when VALU_SRL =>
                    r_l <= srl_l;
                when others =>
                    r_l <= (others => '0');
            end case;
        end process P_LANE_MUX;

        vresult_o(base_bit + 31 downto base_bit) <= r_l;

        -- Carry/overflow ativos tanto em ADD quanto em SUB
        vcarry_o(lane) <= c_l when (valu_ctrl_i = VALU_ADD or valu_ctrl_i = VALU_SUB) else '0';
        voverflow_o(lane) <= ovf_l when (valu_ctrl_i = VALU_ADD or valu_ctrl_i = VALU_SUB) else '0';
    end generate G_LANES;

end architecture rtl;
