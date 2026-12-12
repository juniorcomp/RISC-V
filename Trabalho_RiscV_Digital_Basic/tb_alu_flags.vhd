library ieee;
use ieee.std_logic_1164.all;

-- Testbench unitario para verificar carry_o e overflow_o da ALU escalar em ADD e SUB
entity tb_alu_flags is
end entity tb_alu_flags;

architecture sim of tb_alu_flags is
    constant ALU_ADD    : std_logic_vector(3 downto 0) := "0000";
    constant ALU_SUB    : std_logic_vector(3 downto 0) := "0001";
    constant ALU_AND    : std_logic_vector(3 downto 0) := "0010";
    constant ALU_OR     : std_logic_vector(3 downto 0) := "0011";
    constant ALU_XOR    : std_logic_vector(3 downto 0) := "0100";
    constant ALU_SLL    : std_logic_vector(3 downto 0) := "0101";
    constant ALU_SRL    : std_logic_vector(3 downto 0) := "0110";
    constant ALU_PASS_B : std_logic_vector(3 downto 0) := "0111";

    signal a, b, res      : std_logic_vector(31 downto 0) := (others => '0');
    signal ctrl           : std_logic_vector(3 downto 0)  := ALU_ADD;
    signal z, c, ovf      : std_logic;
begin
    dut : entity work.alu
        port map (
            a_i        => a,
            b_i        => b,
            alu_ctrl_i => ctrl,
            result_o   => res,
            zero_o     => z,
            carry_o    => c,
            overflow_o => ovf
        );

    process
    begin
        -- ADD sem carry e sem overflow: 5 + 3 = 8
        a <= x"00000005"; b <= x"00000003"; ctrl <= ALU_ADD; wait for 10 ns;
        assert res = x"00000008" and z = '0' and c = '0' and ovf = '0'
            report "FAIL ADD simple" severity failure;

        -- ADD com carry sem overflow: 0xFFFFFFFF + 1 = 0
        a <= x"FFFFFFFF"; b <= x"00000001"; ctrl <= ALU_ADD; wait for 10 ns;
        assert res = x"00000000" and z = '1' and c = '1' and ovf = '0'
            report "FAIL ADD carry" severity failure;

        -- ADD com overflow com sinal: 0x7FFFFFFF + 1 = 0x80000000
        a <= x"7FFFFFFF"; b <= x"00000001"; ctrl <= ALU_ADD; wait for 10 ns;
        assert res = x"80000000" and z = '0' and c = '0' and ovf = '1'
            report "FAIL ADD overflow" severity failure;

        -- SUB sem borrow e sem overflow: 5 - 3 = 2 (carry_out C2 = 1, ovf = 0)
        a <= x"00000005"; b <= x"00000003"; ctrl <= ALU_SUB; wait for 10 ns;
        assert res = x"00000002" and z = '0' and c = '1' and ovf = '0'
            report "FAIL SUB 5-3" severity failure;

        -- SUB com borrow sem overflow: 0 - 1 = 0xFFFFFFFF (carry_out C2 = 0, ovf = 0)
        a <= x"00000000"; b <= x"00000001"; ctrl <= ALU_SUB; wait for 10 ns;
        assert res = x"FFFFFFFF" and z = '0' and c = '0' and ovf = '0'
            report "FAIL SUB 0-1" severity failure;

        -- SUB com overflow negativo->positivo: 0x80000000 - 1 = 0x7FFFFFFF (C=1, V=1)
        a <= x"80000000"; b <= x"00000001"; ctrl <= ALU_SUB; wait for 10 ns;
        assert res = x"7FFFFFFF" and z = '0' and c = '1' and ovf = '1'
            report "FAIL SUB overflow neg->pos" severity failure;

        -- SUB com overflow positivo->negativo: 0x7FFFFFFF - 0xFFFFFFFF = 0x80000000 (C=0, V=1)
        a <= x"7FFFFFFF"; b <= x"FFFFFFFF"; ctrl <= ALU_SUB; wait for 10 ns;
        assert res = x"80000000" and z = '0' and c = '0' and ovf = '1'
            report "FAIL SUB overflow pos->neg" severity failure;

        -- SUB igual: 10 - 10 = 0 (Z=1, C=1, V=0)
        a <= x"0000000A"; b <= x"0000000A"; ctrl <= ALU_SUB; wait for 10 ns;
        assert res = x"00000000" and z = '1' and c = '1' and ovf = '0'
            report "FAIL SUB 10-10" severity failure;

        -- SUB zero menos zero: 0 - 0 = 0 (Z=1, C=1, V=0)
        a <= x"00000000"; b <= x"00000000"; ctrl <= ALU_SUB; wait for 10 ns;
        assert res = x"00000000" and z = '1' and c = '1' and ovf = '0'
            report "FAIL SUB 0-0" severity failure;

        -- SUB negacao de INT_MIN: 0 - 0x80000000 = 0x80000000 (Z=0, C=0, V=1)
        a <= x"00000000"; b <= x"80000000"; ctrl <= ALU_SUB; wait for 10 ns;
        assert res = x"80000000" and z = '0' and c = '0' and ovf = '1'
            report "FAIL SUB 0-INT_MIN" severity failure;

        -- Operacoes logicas/shift/PASS_B devem manter C=0 e V=0
        a <= x"FFFFFFFF"; b <= x"00000001";
        ctrl <= ALU_AND; wait for 10 ns; assert c = '0' and ovf = '0' report "FAIL AND flags" severity failure;
        ctrl <= ALU_OR;  wait for 10 ns; assert c = '0' and ovf = '0' report "FAIL OR flags" severity failure;
        ctrl <= ALU_XOR; wait for 10 ns; assert c = '0' and ovf = '0' report "FAIL XOR flags" severity failure;
        ctrl <= ALU_SLL; wait for 10 ns; assert c = '0' and ovf = '0' report "FAIL SLL flags" severity failure;
        ctrl <= ALU_SRL; wait for 10 ns; assert c = '0' and ovf = '0' report "FAIL SRL flags" severity failure;
        ctrl <= ALU_PASS_B; wait for 10 ns; assert c = '0' and ovf = '0' report "FAIL PASS_B flags" severity failure;

        report "PASS_ALU_FLAGS: Scalar ALU ADD/SUB carry_o and overflow_o VERIFIED!" severity note;
        wait;
    end process;
end architecture sim;
