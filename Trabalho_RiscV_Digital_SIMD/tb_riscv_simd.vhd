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
    constant OP_VEC0  : std_logic_vector(6 downto 0) := "0001011"; -- custom-0
    constant OP_VEC1  : std_logic_vector(6 downto 0) := "0101011"; -- custom-1 (VAUIPC)
    constant NOP_INS  : std_logic_vector(31 downto 0) := x"00000013";

    constant IMEM : mem_t := (
        -- 8 instrucoes vetoriais + forwarding + v0 gravavel
        0  => enc_i(1, 0, "010", 0, OP_VEC0),                 -- vaddi v0, v0, 1  ([1,1,1,1] - v0 writable!)
        1  => enc_i(4, 0, "010", 1, OP_VEC0),                 -- vaddi v1, v0, 4  ([5,5,5,5] - EX fwd)
        2  => enc_i(2, 0, "010", 2, OP_VEC0),                 -- vaddi v2, v0, 2  ([3,3,3,3] - MEM fwd)
        3  => enc_r("0000000", 2, 1, "000", 3, OP_VEC0),      -- vadd  v3, v1, v2 ([8,8,8,8])
        4  => enc_r("0100000", 2, 1, "000", 4, OP_VEC0),      -- vsub  v4, v1, v2 ([2,2,2,2])
        5  => enc_i(2, 1, "011", 5, OP_VEC0),                 -- vslli v5, v1, 2  ([20,20,20,20])
        6  => enc_r("0000000", 4, 3, "001", 6, OP_VEC0),      -- vsll  v6, v3, v4 ([32,32,32,32])
        7  => enc_i(1, 6, "111", 7, OP_VEC0),                 -- vsrli v7, v6, 1  ([16,16,16,16])
        8  => enc_r("0000000", 2, 6, "101", 8, OP_VEC0),      -- vsrl  v8, v6, v2 ([4,4,4,4])
        9  => enc_u(1, 9, OP_VEC1),                           -- vauipc v9, 1     ([0x1024,...], PC=36)
        -- Coexistencia com pipeline escalar RV32I + load-use + pausa
        10 => enc_i(10, 0, "000", 1, OP_IMM),                 -- addi x1, x0, 10
        11 => enc_i(7,  0, "000", 2, OP_IMM),                 -- addi x2, x0, 7
        12 => enc_r("0000000", 2, 1, "000", 3, OP_REG),       -- add  x3, x1, x2 (=17)
        13 => enc_s(0,  3, 0, "010", OP_STORE),               -- sw   x3, 0(x0)
        14 => enc_i(0,  0, "010", 4, OP_LOAD),                -- lw   x4, 0(x0) (=17)
        15 => enc_r("0000000", 1, 4, "000", 5, OP_REG),       -- add  x5, x4, x1 (=27, load-use!)
        16 => enc_i(50, 0, "010", 10, OP_VEC0),               -- vaddi v10, v0, 50 ([51,51,51,51] - pause test)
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

    imem_data <= IMEM(to_integer(unsigned(imem_addr(7 downto 2))));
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

        for cyc in 1 to 35 loop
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

        -- Verificacao das 8 instrucoes vetoriais (todas as 4 lanes)
        check_vreg(0,  1,    "vaddi + v0 writable");
        check_vreg(1,  5,    "vaddi + EX fwd");
        check_vreg(2,  3,    "vaddi + MEM fwd");
        check_vreg(3,  8,    "vadd");
        check_vreg(4,  2,    "vsub");
        check_vreg(5,  20,   "vslli");
        check_vreg(6,  32,   "vsll");
        check_vreg(7,  16,   "vsrli");
        check_vreg(8,  4,    "vsrl");
        check_vreg(9,  4132, "vauipc (0x1024)");
        check_vreg(10, 51,   "vaddi after pause/resume");

        -- Coexistencia escalar
        check_reg(1, 10, "scalar addi");
        check_reg(2, 7,  "scalar addi");
        check_reg(3, 17, "scalar add");
        check_reg(4, 17, "scalar lw");
        check_reg(5, 27, "scalar load-use + add");
        assert stall_cnt >= 1 report "FAIL scalar load-use stall in SIMD CPU" severity failure;

        report "PASS_SIMD: All 8 vector instructions (4 lanes), v0 writability, vector forwarding, " &
               "scalar RV32I coexistence (stalls=" & integer'image(stall_cnt) &
               "), reset, and load_enable pause VERIFIED!" severity note;

        sim_done <= true;
        wait;
    end process;
end architecture sim;
