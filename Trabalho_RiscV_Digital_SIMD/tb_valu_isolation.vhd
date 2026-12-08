library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Testbench unitario da Vector ALU: comprova isolamento de carry, overflow e shifts entre as 4 lanes
entity tb_valu_isolation is
end entity tb_valu_isolation;

architecture sim of tb_valu_isolation is
    signal va, vb, vres : std_logic_vector(127 downto 0) := (others => '0');
    signal ctrl         : std_logic_vector(3 downto 0) := "0000";
    signal vcarry, vovf : std_logic_vector(3 downto 0);
begin
    dut : entity work.vector_alu
        port map (
            va_i => va, vb_i => vb, valu_ctrl_i => ctrl,
            vresult_o => vres, vcarry_o => vcarry, voverflow_o => vovf
        );

    process
    begin
        -- Teste 1: ADD com valores distintos nas 4 lanes
        -- Lane 0: 0x00000005 + 0x00000003 = 0x00000008 (C=0, V=0)
        -- Lane 1: 0xFFFFFFFF + 0x00000001 = 0x00000000 (C=1, V=0) -> ZERO vazamento para Lane 2!
        -- Lane 2: 0x7FFFFFFF + 0x00000001 = 0x80000000 (C=0, V=1) -> overflow com sinal isolado!
        -- Lane 3: 0x00000001 + 0x00000002 = 0x00000003 (C=0, V=0)
        va   <= x"00000001" & x"7FFFFFFF" & x"FFFFFFFF" & x"00000005";
        vb   <= x"00000002" & x"00000001" & x"00000001" & x"00000003";
        ctrl <= "0000"; -- VALU_ADD
        wait for 10 ns;
        assert vres(31 downto 0)   = x"00000008" report "FAIL ADD lane 0" severity failure;
        assert vres(63 downto 32)  = x"00000000" report "FAIL ADD lane 1" severity failure;
        assert vres(95 downto 64)  = x"80000000" report "FAIL ADD lane 2 (carry leaked?)" severity failure;
        assert vres(127 downto 96) = x"00000003" report "FAIL ADD lane 3" severity failure;
        assert vcarry = "0010" report "FAIL vcarry_o expected 0010" severity failure;
        assert vovf   = "0100" report "FAIL voverflow_o expected 0100" severity failure;

        -- Teste 2: SLL de borda (bit 31 deslocado p/ fora nao vaza para a lane seguinte)
        va   <= x"00000001" & x"80000000" & x"00000001" & x"80000000";
        vb   <= x"00000001" & x"00000001" & x"00000001" & x"00000001";
        ctrl <= "0101"; -- VALU_SLL
        wait for 10 ns;
        assert vres(31 downto 0)   = x"00000000" report "FAIL SLL lane 0" severity failure;
        assert vres(63 downto 32)  = x"00000002" report "FAIL SLL lane 1 (bit leaked!)" severity failure;
        assert vres(95 downto 64)  = x"00000000" report "FAIL SLL lane 2" severity failure;
        assert vres(127 downto 96) = x"00000002" report "FAIL SLL lane 3 (bit leaked!)" severity failure;

        -- Teste 3: SRL de borda (bit 0 deslocado p/ fora nao vaza para a lane anterior)
        va   <= x"00000001" & x"80000000" & x"00000001" & x"80000000";
        vb   <= x"00000001" & x"00000001" & x"00000001" & x"00000001";
        ctrl <= "0110"; -- VALU_SRL
        wait for 10 ns;
        assert vres(31 downto 0)   = x"40000000" report "FAIL SRL lane 0 (bit leaked!)" severity failure;
        assert vres(63 downto 32)  = x"00000000" report "FAIL SRL lane 1" severity failure;
        assert vres(95 downto 64)  = x"40000000" report "FAIL SRL lane 2 (bit leaked!)" severity failure;
        assert vres(127 downto 96) = x"00000000" report "FAIL SRL lane 3" severity failure;

        report "PASS_VALU_ISOLATION: 4-lane carry (vcarry_o=0010), overflow (voverflow_o=0100), and SLL/SRL boundary isolation VERIFIED!" severity note;
        wait;
    end process;
end architecture sim;
