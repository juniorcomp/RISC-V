library ieee;
use ieee.std_logic_1164.all;

-- Testbench autoverificavel para o Somador/Subtrator Vetorial CLA de 32 bits
-- Executa todos os 35 vetores de test_cases.tv (modos de 4, 8, 16 e 32 bits)
entity tb_vector_adder is
end entity tb_vector_adder;

architecture sim of tb_vector_adder is
    signal a, b, s : std_logic_vector(31 downto 0) := (others => '0');
    signal m       : std_logic := '0';
    signal vs      : std_logic_vector(1 downto 0) := "00";

    type vec_t is record
        a   : std_logic_vector(31 downto 0);
        b   : std_logic_vector(31 downto 0);
        m   : std_logic;
        vs  : std_logic_vector(1 downto 0);
        exp : std_logic_vector(31 downto 0);
    end record;

    type vec_array_t is array (1 to 35) of vec_t;

    constant VECTORS : vec_array_t := (
        -- 11 vetores principais (testbench.dig / test_cases.tv)
        1  => (x"00000001", x"00000002", '0', "11", x"00000003"),
        2  => (x"00000005", x"00000002", '1', "11", x"00000003"),
        3  => (x"10002000", x"00030004", '0', "11", x"10032004"),
        4  => (x"00010002", x"00030004", '0', "10", x"00040006"),
        5  => (x"000A000F", x"00020005", '1', "10", x"0008000A"),
        6  => (x"FFF00001", x"00200001", '0', "10", x"00100002"),
        7  => (x"10203040", x"01020304", '0', "01", x"11223344"),
        8  => (x"FFCCBBAA", x"0F0C0B0A", '1', "01", x"F0C0B0A0"),
        9  => (x"12345678", x"87654321", '0', "00", x"99999999"),
        10 => (x"FEDCBA98", x"11111111", '1', "00", x"EDCBA987"),
        11 => (x"88888888", x"88888888", '0', "00", x"00000000"),
        -- 6 casos de borda: 4 bits ("00")
        12 => (x"00000000", x"00000000", '0', "00", x"00000000"),
        13 => (x"00000000", x"00000000", '1', "00", x"00000000"),
        14 => (x"FFFFFFFF", x"00000000", '0', "00", x"FFFFFFFF"),
        15 => (x"FFFFFFFF", x"11111111", '0', "00", x"00000000"),
        16 => (x"00000000", x"11111111", '1', "00", x"FFFFFFFF"),
        17 => (x"00000000", x"00000001", '1', "00", x"0000000F"),
        -- 6 casos de borda: 8 bits ("01")
        18 => (x"00000000", x"00000000", '0', "01", x"00000000"),
        19 => (x"00000000", x"00000000", '1', "01", x"00000000"),
        20 => (x"FFFFFFFF", x"00000000", '0', "01", x"FFFFFFFF"),
        21 => (x"FFFFFFFF", x"01010101", '0', "01", x"00000000"),
        22 => (x"00000000", x"01010101", '1', "01", x"FFFFFFFF"),
        23 => (x"00000000", x"00000001", '1', "01", x"000000FF"),
        -- 6 casos de borda: 16 bits ("10")
        24 => (x"00000000", x"00000000", '0', "10", x"00000000"),
        25 => (x"00000000", x"00000000", '1', "10", x"00000000"),
        26 => (x"FFFFFFFF", x"00000000", '0', "10", x"FFFFFFFF"),
        27 => (x"FFFFFFFF", x"00010001", '0', "10", x"00000000"),
        28 => (x"00000000", x"00010001", '1', "10", x"FFFFFFFF"),
        29 => (x"00000000", x"00000001", '1', "10", x"0000FFFF"),
        -- 6 casos de borda: 32 bits ("11")
        30 => (x"00000000", x"00000000", '0', "11", x"00000000"),
        31 => (x"00000000", x"00000000", '1', "11", x"00000000"),
        32 => (x"FFFFFFFF", x"00000000", '0', "11", x"FFFFFFFF"),
        33 => (x"FFFFFFFF", x"00000001", '0', "11", x"00000000"),
        34 => (x"00000000", x"00000001", '1', "11", x"FFFFFFFF"),
        35 => (x"0000FFFF", x"00000001", '0', "11", x"00010000")
    );
begin
    dut : entity work.vector_adder_subtractor
        port map (
            A_i       => a,
            B_i       => b,
            mode_i    => m,
            vecSize_i => vs,
            S_o       => s
        );

    process
    begin
        for idx in VECTORS'range loop
            a  <= VECTORS(idx).a;
            b  <= VECTORS(idx).b;
            m  <= VECTORS(idx).m;
            vs <= VECTORS(idx).vs;
            wait for 5 ns;
            assert s = VECTORS(idx).exp
                report "FAIL vector " & integer'image(idx)
                severity failure;
        end loop;

        report "PASS_AVX_ALL: All 35/35 test vectors PASSED in GHDL 6.0.0!" severity note;
        wait;
    end process;
end architecture sim;
