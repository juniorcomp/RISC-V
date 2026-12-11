library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Testbench unitario da Vector ALU (CLA hierarquico + shifts isolados):
-- comprova isolamento de carry, overflow e shifts entre elementos de 4, 8, 16 e 32 bits
entity tb_valu_isolation is
end entity tb_valu_isolation;

architecture sim of tb_valu_isolation is
    signal va, vb, vres : std_logic_vector(127 downto 0) := (others => '0');
    signal ctrl         : std_logic_vector(3 downto 0) := "0000";
    signal vec_size     : std_logic_vector(1 downto 0) := "11";
    signal vcarry, vovf : std_logic_vector(3 downto 0);
begin
    dut : entity work.vector_alu
        port map (
            va_i        => va,
            vb_i        => vb,
            valu_ctrl_i => ctrl,
            vec_size_i  => vec_size,
            vresult_o   => vres,
            vcarry_o    => vcarry,
            voverflow_o => vovf
        );

    process
    begin
        -- =====================================================================
        -- MODO 32 BITS (vec_size = "11")
        -- =====================================================================
        vec_size <= "11";

        -- ADD 32b: carry/overflow isolados por lane
        -- Lane 0: 5 + 3 = 8 (C=0, V=0)
        -- Lane 1: 0xFFFFFFFF + 1 = 0x00000000 (C=1, V=0) -> ZERO vazamento para Lane 2
        -- Lane 2: 0x7FFFFFFF + 1 = 0x80000000 (C=0, V=1) -> overflow com sinal isolado
        -- Lane 3: 1 + 2 = 3 (C=0, V=0)
        va   <= x"00000001" & x"7FFFFFFF" & x"FFFFFFFF" & x"00000005";
        vb   <= x"00000002" & x"00000001" & x"00000001" & x"00000003";
        ctrl <= "0000"; -- VALU_ADD
        wait for 10 ns;
        assert vres(31 downto 0)   = x"00000008" report "FAIL ADD32 lane 0" severity failure;
        assert vres(63 downto 32)  = x"00000000" report "FAIL ADD32 lane 1" severity failure;
        assert vres(95 downto 64)  = x"80000000" report "FAIL ADD32 lane 2" severity failure;
        assert vres(127 downto 96) = x"00000003" report "FAIL ADD32 lane 3" severity failure;
        assert vcarry = "0010" report "FAIL ADD32 vcarry_o expected 0010" severity failure;
        assert vovf   = "0100" report "FAIL ADD32 voverflow_o expected 0100" severity failure;

        -- SUB 32b: borrow e overflow com sinal ativos na depuracao
        -- Lane 0: 5 - 3 = 2 (C=1, V=0)
        -- Lane 1: 0 - 1 = 0xFFFFFFFF (C=0, V=0)
        -- Lane 2: 0x80000000 - 1 = 0x7FFFFFFF (C=1, V=1)
        -- Lane 3: 10 - 10 = 0 (C=1, V=0)
        va   <= x"0000000A" & x"80000000" & x"00000000" & x"00000005";
        vb   <= x"0000000A" & x"00000001" & x"00000001" & x"00000003";
        ctrl <= "0001"; -- VALU_SUB
        wait for 10 ns;
        assert vres(31 downto 0)   = x"00000002" report "FAIL SUB32 lane 0" severity failure;
        assert vres(63 downto 32)  = x"FFFFFFFF" report "FAIL SUB32 lane 1" severity failure;
        assert vres(95 downto 64)  = x"7FFFFFFF" report "FAIL SUB32 lane 2" severity failure;
        assert vres(127 downto 96) = x"00000000" report "FAIL SUB32 lane 3" severity failure;
        assert vcarry = "1101" report "FAIL SUB32 vcarry_o expected 1101" severity failure;
        assert vovf   = "0100" report "FAIL SUB32 voverflow_o expected 0100" severity failure;

        -- SLL 32b: bit 31 nao vaza entre lanes
        va   <= x"00000001" & x"80000000" & x"00000001" & x"80000000";
        vb   <= x"00000001" & x"00000001" & x"00000001" & x"00000001";
        ctrl <= "0101"; -- VALU_SLL
        wait for 10 ns;
        assert vres(31 downto 0)   = x"00000000" report "FAIL SLL32 lane 0" severity failure;
        assert vres(63 downto 32)  = x"00000002" report "FAIL SLL32 lane 1" severity failure;
        assert vres(95 downto 64)  = x"00000000" report "FAIL SLL32 lane 2" severity failure;
        assert vres(127 downto 96) = x"00000002" report "FAIL SLL32 lane 3" severity failure;

        -- SRL 32b: bit 0 nao vaza entre lanes
        ctrl <= "0110"; -- VALU_SRL
        wait for 10 ns;
        assert vres(31 downto 0)   = x"40000000" report "FAIL SRL32 lane 0" severity failure;
        assert vres(63 downto 32)  = x"00000000" report "FAIL SRL32 lane 1" severity failure;
        assert vres(95 downto 64)  = x"40000000" report "FAIL SRL32 lane 2" severity failure;
        assert vres(127 downto 96) = x"00000000" report "FAIL SRL32 lane 3" severity failure;

        -- =====================================================================
        -- MODO 16 BITS (vec_size = "10")
        -- =====================================================================
        vec_size <= "10";

        -- ADD 16b: 0xFFF00001 + 0x00200001 = 0x00100002 (sem vazamento bit 15->16)
        va   <= x"FFF00001" & x"FFF00001" & x"FFF00001" & x"FFF00001";
        vb   <= x"00200001" & x"00200001" & x"00200001" & x"00200001";
        ctrl <= "0000";
        wait for 10 ns;
        assert vres = x"00100002" & x"00100002" & x"00100002" & x"00100002"
            report "FAIL ADD16 isolation" severity failure;

        -- SUB 16b: 0x00000000 - 0x00000001 = 0x0000FFFF (borrow contido)
        va   <= (others => '0');
        vb   <= x"00000001" & x"00000001" & x"00000001" & x"00000001";
        ctrl <= "0001";
        wait for 10 ns;
        assert vres = x"0000FFFF" & x"0000FFFF" & x"0000FFFF" & x"0000FFFF"
            report "FAIL SUB16 borrow isolation" severity failure;
        assert vcarry = "1111" and vovf = "0000"
            report "FAIL SUB16 MSB subelement flags" severity failure;

        -- SLL/SRL 16b: fronteira de 16 bits (casos zero e nao-nulos + shifts heterogeneos)
        va   <= x"80008000" & x"80008000" & x"80008000" & x"80008000";
        vb   <= x"00010001" & x"00010001" & x"00010001" & x"00010001";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL SLL16 boundary zero" severity failure;

        va   <= x"00010001" & x"00010001" & x"00010001" & x"00010001";
        ctrl <= "0110";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL SRL16 boundary zero" severity failure;

        va   <= x"80018001" & x"80018001" & x"80018001" & x"80018001";
        vb   <= x"00010001" & x"00010001" & x"00010001" & x"00010001";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = x"00020002" & x"00020002" & x"00020002" & x"00020002"
            report "FAIL SLL16 non-zero isolation" severity failure;

        ctrl <= "0110";
        wait for 10 ns;
        assert vres = x"40004000" & x"40004000" & x"40004000" & x"40004000"
            report "FAIL SRL16 non-zero isolation" severity failure;

        va   <= x"00010001" & x"00010001" & x"00010001" & x"00010001";
        vb   <= x"00040001" & x"00040001" & x"00040001" & x"00040001";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = x"00100002" & x"00100002" & x"00100002" & x"00100002"
            report "FAIL SLL16 per-element shamt" severity failure;

        -- =====================================================================
        -- MODO 8 BITS (vec_size = "01")
        -- =====================================================================
        vec_size <= "01";

        -- ADD 8b: 0xFFFFFFFF + 0x01010101 = 0x00000000 (carry no subelemento MSB = 1)
        va   <= (others => '1');
        vb   <= x"01010101" & x"01010101" & x"01010101" & x"01010101";
        ctrl <= "0000";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL ADD8 wrap-around" severity failure;
        assert vcarry = "1111" and vovf = "0000"
            report "FAIL ADD8 MSB subelement flags" severity failure;

        -- SUB 8b: 0x00000000 - 0x00000001 = 0x000000FF
        va   <= (others => '0');
        vb   <= x"00000001" & x"00000001" & x"00000001" & x"00000001";
        ctrl <= "0001";
        wait for 10 ns;
        assert vres = x"000000FF" & x"000000FF" & x"000000FF" & x"000000FF"
            report "FAIL SUB8 borrow isolation" severity failure;

        -- SLL/SRL 8b: fronteira de 8 bits (casos zero e nao-nulos + shifts heterogeneos)
        va   <= x"80808080" & x"80808080" & x"80808080" & x"80808080";
        vb   <= x"01010101" & x"01010101" & x"01010101" & x"01010101";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL SLL8 boundary zero" severity failure;

        va   <= x"01010101" & x"01010101" & x"01010101" & x"01010101";
        ctrl <= "0110";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL SRL8 boundary zero" severity failure;

        va   <= x"81818181" & x"81818181" & x"81818181" & x"81818181";
        vb   <= x"01010101" & x"01010101" & x"01010101" & x"01010101";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = x"02020202" & x"02020202" & x"02020202" & x"02020202"
            report "FAIL SLL8 non-zero isolation" severity failure;

        ctrl <= "0110";
        wait for 10 ns;
        assert vres = x"40404040" & x"40404040" & x"40404040" & x"40404040"
            report "FAIL SRL8 non-zero isolation" severity failure;

        va   <= x"01010101" & x"01010101" & x"01010101" & x"01010101";
        vb   <= x"03020100" & x"03020100" & x"03020100" & x"03020100";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = x"08040201" & x"08040201" & x"08040201" & x"08040201"
            report "FAIL SLL8 per-element shamt" severity failure;

        -- =====================================================================
        -- MODO 4 BITS (vec_size = "00")
        -- =====================================================================
        vec_size <= "00";

        -- ADD 4b: 0x88888888 + 0x88888888 = 0x00000000 (-8 + -8 => C=1, V=1 no nibble MSB)
        va   <= x"88888888" & x"88888888" & x"88888888" & x"88888888";
        vb   <= x"88888888" & x"88888888" & x"88888888" & x"88888888";
        ctrl <= "0000";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL ADD4 wrap-around" severity failure;
        assert vcarry = "1111" and vovf = "1111"
            report "FAIL ADD4 MSB subelement flags" severity failure;

        -- SUB 4b: 0x00000000 - 0x00000001 = 0x0000000F
        va   <= (others => '0');
        vb   <= x"00000001" & x"00000001" & x"00000001" & x"00000001";
        ctrl <= "0001";
        wait for 10 ns;
        assert vres = x"0000000F" & x"0000000F" & x"0000000F" & x"0000000F"
            report "FAIL SUB4 borrow isolation" severity failure;

        -- SLL/SRL 4b: fronteira de 4 bits (casos zero e nao-nulos + shifts heterogeneos)
        va   <= x"88888888" & x"88888888" & x"88888888" & x"88888888";
        vb   <= x"11111111" & x"11111111" & x"11111111" & x"11111111";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL SLL4 boundary zero" severity failure;

        va   <= x"11111111" & x"11111111" & x"11111111" & x"11111111";
        ctrl <= "0110";
        wait for 10 ns;
        assert vres = (127 downto 0 => '0') report "FAIL SRL4 boundary zero" severity failure;

        va   <= x"99999999" & x"99999999" & x"99999999" & x"99999999";
        vb   <= x"11111111" & x"11111111" & x"11111111" & x"11111111";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = x"22222222" & x"22222222" & x"22222222" & x"22222222"
            report "FAIL SLL4 non-zero isolation" severity failure;

        ctrl <= "0110";
        wait for 10 ns;
        assert vres = x"44444444" & x"44444444" & x"44444444" & x"44444444"
            report "FAIL SRL4 non-zero isolation" severity failure;

        va   <= x"11111111" & x"11111111" & x"11111111" & x"11111111";
        vb   <= x"32103210" & x"32103210" & x"32103210" & x"32103210";
        ctrl <= "0101";
        wait for 10 ns;
        assert vres = x"84218421" & x"84218421" & x"84218421" & x"84218421"
            report "FAIL SLL4 per-element shamt" severity failure;

        report "PASS_VALU_ISOLATION: CLA 4-lane ADD/SUB carry/overflow and 4/8/16/32-bit boundary isolation VERIFIED!" severity note;
        wait;
    end process;
end architecture sim;
