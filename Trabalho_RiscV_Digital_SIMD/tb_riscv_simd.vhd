library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_riscv_simd is
end entity tb_riscv_simd;

architecture sim of tb_riscv_simd is
    constant CLK_PERIOD : time := 10 ns;

    signal clk          : std_logic := '0';
    signal reset        : std_logic := '1';
    signal load_enable  : std_logic := '0';

    signal imem_addr    : std_logic_vector(31 downto 0);
    signal imem_data    : std_logic_vector(31 downto 0);
    signal dmem_addr    : std_logic_vector(31 downto 0);
    signal dmem_wdata   : std_logic_vector(31 downto 0);
    signal dmem_rdata   : std_logic_vector(31 downto 0);
    signal dmem_we      : std_logic;

    signal pc_debug     : std_logic_vector(31 downto 0);
    signal instr_debug  : std_logic_vector(31 downto 0);
    signal alu_debug    : std_logic_vector(31 downto 0);
    signal reg_debug    : std_logic_vector(31 downto 0);
    signal reg_sel      : std_logic_vector(4 downto 0) := (others => '0');
    signal stage_if_pc  : std_logic_vector(31 downto 0);
    signal stage_id_pc  : std_logic_vector(31 downto 0);
    signal stage_ex_pc  : std_logic_vector(31 downto 0);
    signal hazard_stall : std_logic;
    signal hazard_flush : std_logic;

    signal vreg_lane0   : std_logic_vector(31 downto 0);
    signal vreg_lane1   : std_logic_vector(31 downto 0);
    signal vreg_lane2   : std_logic_vector(31 downto 0);
    signal vreg_lane3   : std_logic_vector(31 downto 0);
    signal vreg_sel     : std_logic_vector(4 downto 0) := (others => '0');
    signal valu_lane0   : std_logic_vector(31 downto 0);
    signal valu_lane1   : std_logic_vector(31 downto 0);
    signal valu_lane2   : std_logic_vector(31 downto 0);
    signal valu_lane3   : std_logic_vector(31 downto 0);
    signal alu_carry    : std_logic;
    signal alu_overflow : std_logic;
    signal valu_carry   : std_logic_vector(3 downto 0);
    signal valu_ovf     : std_logic_vector(3 downto 0);

    type mem_t is array (0 to 63) of std_logic_vector(31 downto 0);

    function enc_r(f7 : std_logic_vector(6 downto 0); rs2, rs1 : integer;
                   f3 : std_logic_vector(2 downto 0); rd : integer;
                   op : std_logic_vector(6 downto 0)) return std_logic_vector is
    begin
        return f7 & std_logic_vector(to_unsigned(rs2, 5)) &
               std_logic_vector(to_unsigned(rs1, 5)) & f3 &
               std_logic_vector(to_unsigned(rd, 5)) & op;
    end function;

    function enc_i(imm : integer; rs1 : integer; f3 : std_logic_vector(2 downto 0);
                   rd : integer; op : std_logic_vector(6 downto 0)) return std_logic_vector is
    begin
        return std_logic_vector(to_signed(imm, 12)) &
               std_logic_vector(to_unsigned(rs1, 5)) & f3 &
               std_logic_vector(to_unsigned(rd, 5)) & op;
    end function;

    function enc_s(imm : integer; rs2, rs1 : integer;
                   f3 : std_logic_vector(2 downto 0);
                   op : std_logic_vector(6 downto 0)) return std_logic_vector is
        variable v : std_logic_vector(11 downto 0);
    begin
        v := std_logic_vector(to_signed(imm, 12));
        return v(11 downto 5) & std_logic_vector(to_unsigned(rs2, 5)) &
               std_logic_vector(to_unsigned(rs1, 5)) & f3 & v(4 downto 0) & op;
    end function;

    function enc_u(imm20 : integer; rd : integer;
                   op : std_logic_vector(6 downto 0)) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(imm20, 20)) &
               std_logic_vector(to_unsigned(rd, 5)) & op;
    end function;

    constant OP_REG   : std_logic_vector(6 downto 0) := "0110011";
    constant OP_IMM   : std_logic_vector(6 downto 0) := "0010011";
    constant OP_LOAD  : std_logic_vector(6 downto 0) := "0000011";
    constant OP_STORE : std_logic_vector(6 downto 0) := "0100011";
    constant OP_VEC0  : std_logic_vector(6 downto 0) := "0001011"; -- custom-0 (vadd/vsub/vsll/vsrl/vslli/vsrli)
    constant OP_VEC1  : std_logic_vector(6 downto 0) := "0101011"; -- custom-1 (vauipc)
    constant OP_VEC2  : std_logic_vector(6 downto 0) := "1011011"; -- custom-2 (vaddi.<w>)
    constant NOP_INS  : std_logic_vector(31 downto 0) := x"00000013";

    constant VS_4B    : std_logic_vector(1 downto 0) := "00";
    constant VS_8B    : std_logic_vector(1 downto 0) := "01";
    constant VS_16B   : std_logic_vector(1 downto 0) := "10";
    constant VS_32B   : std_logic_vector(1 downto 0) := "11";

    function enc_vshift_i(vs : std_logic_vector(1 downto 0); shamt, rs1 : integer;
                          f3 : std_logic_vector(2 downto 0);
                          rd : integer) return std_logic_vector is
    begin
        return "00000" & vs & std_logic_vector(to_unsigned(shamt, 5)) &
               std_logic_vector(to_unsigned(rs1, 5)) & f3 &
               std_logic_vector(to_unsigned(rd, 5)) & OP_VEC0;
    end function;

    constant IMEM : mem_t := (
        -- 8 instrucoes vetoriais (32 bits, vecSize="11") + forwarding + v0 gravavel
        0  => enc_i(1, 0, '0' & VS_32B, 0, OP_VEC2),          -- vaddi.32 v0, v0, 1  ([1,1,1,1] - v0 writable!)
        1  => enc_i(4, 0, '0' & VS_32B, 1, OP_VEC2),          -- vaddi.32 v1, v0, 4  ([5,5,5,5] - EX fwd)
        2  => enc_i(2, 0, '0' & VS_32B, 2, OP_VEC2),          -- vaddi.32 v2, v0, 2  ([3,3,3,3] - MEM fwd)
        3  => enc_r("00000" & VS_32B, 2, 1, "000", 3, OP_VEC0), -- vadd.32  v3, v1, v2 ([8,8,8,8])
        4  => enc_r("01000" & VS_32B, 2, 1, "000", 4, OP_VEC0), -- vsub.32  v4, v1, v2 ([2,2,2,2])
        5  => enc_vshift_i(VS_32B, 2, 1, "011", 5),           -- vslli.32 v5, v1, 2  ([20,20,20,20])
        6  => enc_r("00000" & VS_32B, 4, 3, "001", 6, OP_VEC0), -- vsll.32  v6, v3, v4 ([32,32,32,32])
        7  => enc_vshift_i(VS_32B, 1, 6, "111", 7),           -- vsrli.32 v7, v6, 1  ([16,16,16,16])
        8  => enc_r("00000" & VS_32B, 2, 6, "101", 8, OP_VEC0), -- vsrl.32  v8, v6, v2 ([4,4,4,4])
        9  => enc_u(1, 9, OP_VEC1),                           -- vauipc   v9, 1      ([0x1024,...], PC=36)
        -- Coexistencia com pipeline escalar RV32I + load-use + pausa + vaddi legado
        10 => enc_i(10, 0, "000", 1, OP_IMM),                 -- addi x1, x0, 10
        11 => enc_i(7,  0, "000", 2, OP_IMM),                 -- addi x2, x0, 7
        12 => enc_r("0000000", 2, 1, "000", 3, OP_REG),       -- add  x3, x1, x2 (=17)
        13 => enc_s(0,  3, 0, "010", OP_STORE),               -- sw   x3, 0(x0)
        14 => enc_i(0,  0, "010", 4, OP_LOAD),                -- lw   x4, 0(x0) (=17)
        15 => enc_r("0000000", 1, 4, "000", 5, OP_REG),       -- add  x5, x4, x1 (=27, load-use!)
        16 => enc_i(50, 0, '0' & VS_32B, 10, OP_VEC2),        -- vaddi.32 v10, v0, 50 ([51,51,51,51] - pause test)
        17 => enc_i(7, 10, "010", 10, OP_VEC0),               -- vaddi legado (custom-0, funct3=010 -> [58,58,58,58])
        -- Bateria multi-largura AVX na CPU (4, 8 e 16 bits, incluindo vsll/vsrl tipo-R e valores nao-nulos)
        18 => enc_r("01000" & VS_32B, 0, 0, "000", 11, OP_VEC0), -- vsub.32  v11, v0, v0   ([0,0,0,0])
        -- 4 bits (vecSize = "00")
        19 => enc_i(9,  11, '0' & VS_4B, 12, OP_VEC2),        -- vaddi.4  v12, v11, 9   (0x99999999)
        20 => enc_r("00000" & VS_4B, 12, 12, "000", 13, OP_VEC0), -- vadd.4 v13, v12, v12 (0x22222222 - wrap sem vazar)
        21 => enc_i(1,  11, '0' & VS_4B, 14, OP_VEC2),        -- vaddi.4  v14, v11, 1   (0x11111111)
        22 => enc_r("01000" & VS_4B, 14, 11, "000", 15, OP_VEC0), -- vsub.4 v15, v11, v14 (0xFFFFFFFF - borrow nibbles)
        23 => enc_vshift_i(VS_4B, 1, 12, "011", 16),          -- vslli.4  v16, v12, 1   (0x22222222)
        24 => enc_r("00000" & VS_4B, 14, 16, "001", 16, OP_VEC0), -- vsll.4 v16, v16, v14 (0x44444444)
        25 => enc_vshift_i(VS_4B, 1, 12, "111", 17),          -- vsrli.4  v17, v12, 1   (0x44444444)
        26 => enc_r("00000" & VS_4B, 14, 17, "101", 17, OP_VEC0), -- vsrl.4 v17, v17, v14 (0x22222222)
        -- 8 bits (vecSize = "01")
        27 => enc_i(-1,   11, '0' & VS_8B, 18, OP_VEC2),      -- vaddi.8  v18, v11, -1   (0xFFFFFFFF)
        28 => enc_i(1,    11, '0' & VS_8B, 19, OP_VEC2),      -- vaddi.8  v19, v11, 1    (0x01010101)
        29 => enc_r("00000" & VS_8B, 19, 18, "000", 20, OP_VEC0), -- vadd.8 v20, v18, v19  (0x00000000 - wrap bytes)
        30 => enc_r("01000" & VS_8B, 19, 11, "000", 21, OP_VEC0), -- vsub.8 v21, v11, v19  (0xFFFFFFFF - borrow bytes)
        31 => enc_i(-127, 11, '0' & VS_8B, 22, OP_VEC2),      -- vaddi.8  v22, v11, -127 (0x81818181)
        32 => enc_vshift_i(VS_8B, 1, 22, "011", 23),          -- vslli.8  v23, v22, 1    (0x02020202)
        33 => enc_r("00000" & VS_8B, 19, 23, "001", 23, OP_VEC0), -- vsll.8 v23, v23, v19  (0x04040404)
        34 => enc_vshift_i(VS_8B, 1, 22, "111", 24),          -- vsrli.8  v24, v22, 1    (0x40404040)
        35 => enc_r("00000" & VS_8B, 19, 24, "101", 24, OP_VEC0), -- vsrl.8 v24, v24, v19  (0x20202020)
        -- 16 bits (vecSize = "10")
        36 => enc_i(-16, 11, '0' & VS_16B, 25, OP_VEC2),      -- vaddi.16 v25, v11, -16 (0xFFF0FFF0)
        37 => enc_i(32,  11, '0' & VS_16B, 26, OP_VEC2),      -- vaddi.16 v26, v11, 32  (0x00200020)
        38 => enc_r("00000" & VS_16B, 26, 25, "000", 27, OP_VEC0), -- vadd.16 v27, v25, v26 (0x00100010 - sem vazamento)
        39 => enc_i(1,   11, '0' & VS_16B, 28, OP_VEC2),      -- vaddi.16 v28, v11, 1   (0x00010001)
        40 => enc_r("01000" & VS_16B, 28, 11, "000", 29, OP_VEC0), -- vsub.16 v29, v11, v28 (0xFFFFFFFF - borrow 16b)
        41 => enc_vshift_i(VS_16B, 15, 28, "011", 30),        -- vslli.16 v30, v28, 15  (0x80008000)
        42 => enc_r("00000" & VS_16B, 28, 30, "000", 30, OP_VEC0), -- vadd.16 v30, v30, v28 (0x80018001)
        43 => enc_vshift_i(VS_16B, 1, 30, "111", 31),         -- vsrli.16 v31, v30, 1   (0x40004000)
        44 => enc_r("00000" & VS_16B, 28, 31, "101", 31, OP_VEC0), -- vsrl.16 v31, v31, v28 (0x20002000)
        45 => enc_vshift_i(VS_16B, 1, 30, "011", 30),         -- vslli.16 v30, v30, 1   (0x00020002)
        46 => enc_r("00000" & VS_16B, 28, 30, "001", 30, OP_VEC0), -- vsll.16 v30, v30, v28 (0x00040004)
        -- Codificacoes reservadas devem atuar como NOP (nao podem sobrescrever v1 ou v2)
        47 => enc_i(99, 0, "100", 1, OP_VEC2),                -- funct3[2]=1 em custom-2 (reservado)
        48 => enc_r("10000" & VS_32B, 2, 1, "000", 2, OP_VEC0), -- funct7[6]=1 em custom-0 (reservado)
        49 => enc_r("01000" & VS_32B, 2, 1, "101", 2, OP_VEC0), -- vsrl com funct7[5]=1 (reservado)
        -- Teste anti-falso load-use stall: lw x6 em EX seguido por vaddi.32 v11, v6, -1 em ID (rs1=6 coincide numericamente com x6)
        50 => enc_i(0, 0, "010", 6, OP_LOAD),                   -- lw x6, 0(x0) (=17)
        51 => enc_i(-1, 6, '0' & VS_32B, 11, OP_VEC2),          -- vaddi.32 v11, v6, -1 (=32-1=31=0x1F, sem stall)
        others => NOP_INS
    );

    signal dmem : mem_t := (others => (others => '0'));
    signal sim_done : boolean := false;
begin
    dut : entity work.riscv_cpu_vector
        port map (
            clk_i               => clk,
            reset_i             => reset,
            load_enable_i       => load_enable,
            imem_addr_o         => imem_addr,
            imem_data_i         => imem_data,
            dmem_addr_o         => dmem_addr,
            dmem_wdata_o        => dmem_wdata,
            dmem_rdata_i        => dmem_rdata,
            dmem_we_o           => dmem_we,
            pc_debug_o          => pc_debug,
            instr_debug_o       => instr_debug,
            alu_result_debug_o  => alu_debug,
            reg_debug_o         => reg_debug,
            reg_sel_i           => reg_sel,
            stage_if_pc_o       => stage_if_pc,
            stage_id_pc_o       => stage_id_pc,
            stage_ex_pc_o       => stage_ex_pc,
            hazard_stall_o      => hazard_stall,
            hazard_flush_o      => hazard_flush,
            vreg_debug_lane0_o  => vreg_lane0,
            vreg_debug_lane1_o  => vreg_lane1,
            vreg_debug_lane2_o  => vreg_lane2,
            vreg_debug_lane3_o  => vreg_lane3,
            vreg_sel_i          => vreg_sel,
            valu_result_lane0_o => valu_lane0,
            valu_result_lane1_o => valu_lane1,
            valu_result_lane2_o   => valu_lane2,
            valu_result_lane3_o   => valu_lane3,
            alu_carry_debug_o     => alu_carry,
            alu_overflow_debug_o  => alu_overflow,
            valu_carry_debug_o    => valu_carry,
            valu_overflow_debug_o => valu_ovf
        );

    imem_data <= IMEM(to_integer(unsigned(imem_addr(7 downto 2))))
                 when unsigned(imem_addr(31 downto 2)) < 64 else NOP_INS;
    dmem_rdata <= dmem(to_integer(unsigned(dmem_addr(7 downto 2))));

    process(clk)
    begin
        if rising_edge(clk) then
            if dmem_we = '1' then
                dmem(to_integer(unsigned(dmem_addr(7 downto 2)))) <= dmem_wdata;
            end if;
        end if;
    end process;

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    process
        variable stall_cnt : integer := 0;
        variable pc_before_pause : std_logic_vector(31 downto 0);

        procedure check_vreg(vr : integer; expected : integer; msg : string) is
        begin
            vreg_sel <= std_logic_vector(to_unsigned(vr, 5));
            wait for 1 ns;
            assert to_integer(signed(vreg_lane0)) = expected and
                   to_integer(signed(vreg_lane1)) = expected and
                   to_integer(signed(vreg_lane2)) = expected and
                   to_integer(signed(vreg_lane3)) = expected
                report "FAIL " & msg & " v" & integer'image(vr) &
                       " lane0=" & integer'image(to_integer(signed(vreg_lane0))) &
                       " exp=" & integer'image(expected)
                severity failure;
        end procedure;

        procedure check_vreg_hex(vr : integer; exp_slv32 : std_logic_vector(31 downto 0); msg : string) is
        begin
            vreg_sel <= std_logic_vector(to_unsigned(vr, 5));
            wait for 1 ns;
            assert vreg_lane0 = exp_slv32 and
                   vreg_lane1 = exp_slv32 and
                   vreg_lane2 = exp_slv32 and
                   vreg_lane3 = exp_slv32
                report "FAIL " & msg & " v" & integer'image(vr)
                severity failure;
        end procedure;

        procedure check_reg(r : integer; expected : integer; msg : string) is
        begin
            reg_sel <= std_logic_vector(to_unsigned(r, 5));
            wait for 1 ns;
            assert to_integer(signed(reg_debug)) = expected
                report "FAIL " & msg & " x" & integer'image(r) &
                       " got=" & integer'image(to_integer(signed(reg_debug))) &
                       " exp=" & integer'image(expected)
                severity failure;
        end procedure;
    begin
        reset <= '1';
        load_enable <= '0';
        wait for 2 * CLK_PERIOD;
        reset <= '0';

        for cyc in 1 to 70 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            if hazard_stall = '1' then stall_cnt := stall_cnt + 1; end if;

            if cyc = 19 then
                load_enable <= '1';
                pc_before_pause := pc_debug;
                for p in 1 to 4 loop
                    wait until rising_edge(clk);
                    wait for 1 ns;
                    assert pc_debug = pc_before_pause
                        report "FAIL pause: PC moved during load_enable=1"
                        severity failure;
                end loop;
                load_enable <= '0';
            end if;
        end loop;

        -- Verificacao das 8 instrucoes vetoriais 32 bits (todas as 4 lanes)
        check_vreg(0,  1,    "vaddi.32 + v0 writable");
        check_vreg(1,  5,    "vaddi.32 + EX fwd (e protecao contra OP_VADDI reservado)");
        check_vreg(2,  3,    "vaddi.32 + MEM fwd (e protecao contra OP_VECTOR reservado)");
        check_vreg(3,  8,    "vadd.32");
        check_vreg(4,  2,    "vsub.32");
        check_vreg(5,  20,   "vslli.32");
        check_vreg(6,  32,   "vsll.32");
        check_vreg(7,  16,   "vsrli.32");
        check_vreg(8,  4,    "vsrl.32");
        check_vreg(9,  4132, "vauipc (0x1024)");
        check_vreg(10, 58,   "vaddi.32 after pause/resume + legacy custom-0 vaddi");

        -- Coexistencia escalar
        check_reg(1, 10, "scalar addi");
        check_reg(2, 7,  "scalar addi");
        check_reg(3, 17, "scalar add");
        check_reg(4, 17, "scalar lw");
        check_reg(5, 27, "scalar load-use + add");
        check_reg(6, 17, "scalar lw before vector op");
        assert stall_cnt = 1
            report "FAIL expected exact stall_cnt=1 (got " & integer'image(stall_cnt) & ")"
            severity failure;

        -- Verificacao multi-largura AVX (4, 8 e 16 bits, incluindo shifts R-type e resultados nao-nulos)
        check_vreg_hex(11, x"0000001F", "vaddi.32 after lw x6 without false stall");
        check_vreg_hex(12, x"99999999", "vaddi.4");
        check_vreg_hex(13, x"22222222", "vadd.4 wrap-around sem vazamento");
        check_vreg_hex(14, x"11111111", "vaddi.4 1");
        check_vreg_hex(15, x"FFFFFFFF", "vsub.4 borrow");
        check_vreg_hex(16, x"44444444", "vslli.4 + vsll.4 isolation");
        check_vreg_hex(17, x"22222222", "vsrli.4 + vsrl.4 isolation");

        check_vreg_hex(18, x"FFFFFFFF", "vaddi.8 -1");
        check_vreg_hex(19, x"01010101", "vaddi.8 1");
        check_vreg_hex(20, x"00000000", "vadd.8 wrap-around");
        check_vreg_hex(21, x"FFFFFFFF", "vsub.8 borrow");
        check_vreg_hex(22, x"81818181", "vaddi.8 -127");
        check_vreg_hex(23, x"04040404", "vslli.8 + vsll.8 isolation");
        check_vreg_hex(24, x"20202020", "vsrli.8 + vsrl.8 isolation");

        check_vreg_hex(25, x"FFF0FFF0", "vaddi.16 -16");
        check_vreg_hex(26, x"00200020", "vaddi.16 32");
        check_vreg_hex(27, x"00100010", "vadd.16 isolation");
        check_vreg_hex(28, x"00010001", "vaddi.16 1");
        check_vreg_hex(29, x"FFFFFFFF", "vsub.16 borrow");
        check_vreg_hex(30, x"00040004", "vslli.16 + vsll.16 isolation");
        check_vreg_hex(31, x"20002000", "vsrli.16 + vsrl.16 isolation");

        report "PASS_SIMD: All 8 vector instructions across 4/8/16/32-bit AVX widths, v0 writability, " &
               "vector forwarding, scalar RV32I coexistence (stalls=" & integer'image(stall_cnt) &
               "), reset, and load_enable pause VERIFIED!" severity note;

        sim_done <= true;
        wait;
    end process;
end architecture sim;
