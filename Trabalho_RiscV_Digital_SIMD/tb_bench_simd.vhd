library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Benchmark SIMD: calcula y = (a + b) << 1 para 16 elementos em 4 iteracoes vetoriais (4 lanes/iter)
entity tb_bench_simd is
end entity tb_bench_simd;

architecture sim of tb_bench_simd is
    constant CLK_PERIOD : time := 10 ns;
    signal clk, reset, load_enable : std_logic := '0';
    signal imem_addr, imem_data, dmem_addr, dmem_wdata, dmem_rdata : std_logic_vector(31 downto 0);
    signal dmem_we, hazard_stall, hazard_flush, alu_carry, alu_overflow : std_logic;
    signal valu_carry, valu_ovf : std_logic_vector(3 downto 0);
    signal pc_debug, instr_debug, alu_debug, reg_debug : std_logic_vector(31 downto 0);
    signal stage_if_pc, stage_id_pc, stage_ex_pc : std_logic_vector(31 downto 0);
    signal reg_sel, vreg_sel : std_logic_vector(4 downto 0) := (others => '0');
    signal vreg_l0, vreg_l1, vreg_l2, vreg_l3 : std_logic_vector(31 downto 0);
    signal valu_l0, valu_l1, valu_l2, valu_l3 : std_logic_vector(31 downto 0);
    signal sim_done : boolean := false;

    type mem_t is array (0 to 31) of std_logic_vector(31 downto 0);
    function enc_r(f7 : std_logic_vector(6 downto 0); rs2, rs1 : integer; f3 : std_logic_vector(2 downto 0); rd : integer; op : std_logic_vector(6 downto 0)) return std_logic_vector is
    begin
        return f7 & std_logic_vector(to_unsigned(rs2, 5)) & std_logic_vector(to_unsigned(rs1, 5)) & f3 & std_logic_vector(to_unsigned(rd, 5)) & op;
    end function;
    function enc_i(imm : integer; rs1 : integer; f3 : std_logic_vector(2 downto 0); rd : integer; op : std_logic_vector(6 downto 0)) return std_logic_vector is
    begin
        return std_logic_vector(to_signed(imm, 12)) & std_logic_vector(to_unsigned(rs1, 5)) & f3 & std_logic_vector(to_unsigned(rd, 5)) & op;
    end function;
    function enc_b(imm : integer; rs2, rs1 : integer; f3 : std_logic_vector(2 downto 0); op : std_logic_vector(6 downto 0)) return std_logic_vector is
        variable v : std_logic_vector(12 downto 0) := std_logic_vector(to_signed(imm, 13));
    begin
        return v(12) & v(10 downto 5) & std_logic_vector(to_unsigned(rs2, 5)) & std_logic_vector(to_unsigned(rs1, 5)) & f3 & v(4 downto 1) & v(11) & op;
    end function;

    constant OP_IMM  : std_logic_vector(6 downto 0) := "0010011";
    constant OP_BR   : std_logic_vector(6 downto 0) := "1100011";
    constant OP_VEC0 : std_logic_vector(6 downto 0) := "0001011";
    constant OP_VEC2 : std_logic_vector(6 downto 0) := "1011011";
    constant VS_32B  : std_logic_vector(1 downto 0) := "11";
    constant NOP     : std_logic_vector(31 downto 0) := x"00000013";

    function enc_vshift_i(vs : std_logic_vector(1 downto 0); shamt, rs1 : integer;
                          f3 : std_logic_vector(2 downto 0); rd : integer) return std_logic_vector is
    begin
        return "00000" & vs & std_logic_vector(to_unsigned(shamt, 5)) &
               std_logic_vector(to_unsigned(rs1, 5)) & f3 &
               std_logic_vector(to_unsigned(rd, 5)) & OP_VEC0;
    end function;

    -- 4 iteracoes vetoriais x 4 lanes = 16 elementos; cada lane acumula 4*16 = 64 (soma total = 256)
    constant IMEM : mem_t := (
        0 => enc_i(5,  0, '0' & VS_32B, 1, OP_VEC2),           -- vaddi.32 v1, v0, 5  (a = [5,5,5,5])
        1 => enc_i(3,  0, '0' & VS_32B, 2, OP_VEC2),           -- vaddi.32 v2, v0, 3  (b = [3,3,3,3])
        2 => enc_i(4,  0, "000", 3, OP_IMM),                   -- addi     x3, x0, 4  (count = 4 vetores = 16 elem)
        3 => enc_i(0,  0, '0' & VS_32B, 5, OP_VEC2),           -- vaddi.32 v5, v0, 0  (vacc = [0,0,0,0])
        -- LOOP (PC = 16 = word 4):
        4 => enc_r("00000" & VS_32B, 2, 1, "000", 4, OP_VEC0), -- vadd.32  v4, v1, v2 ([8,8,8,8])
        5 => enc_vshift_i(VS_32B, 1, 4, "011", 4),             -- vslli.32 v4, v4, 1  ([16,16,16,16])
        6 => enc_r("00000" & VS_32B, 4, 5, "000", 5, OP_VEC0), -- vadd.32  v5, v5, v4 (vacc += [16,16,16,16])
        7 => enc_i(-1, 3, "000", 3, OP_IMM),            -- addi     x3, x3, -1 (count--)
        8 => enc_b(-16, 0, 3, "001", OP_BR),            -- bne      x3, x0, -16
        9 => enc_i(1,  0, "000", 6, OP_IMM),            -- addi     x6, x0, 1  (done flag)
        others => NOP
    );
    signal dmem : mem_t := (others => (others => '0'));
begin
    dut : entity work.riscv_cpu_vector
        port map (
            clk_i => clk, reset_i => reset, load_enable_i => load_enable,
            imem_addr_o => imem_addr, imem_data_i => imem_data,
            dmem_addr_o => dmem_addr, dmem_wdata_o => dmem_wdata,
            dmem_rdata_i => dmem_rdata, dmem_we_o => dmem_we,
            pc_debug_o => pc_debug, instr_debug_o => instr_debug,
            alu_result_debug_o => alu_debug, reg_debug_o => reg_debug,
            reg_sel_i => reg_sel, stage_if_pc_o => stage_if_pc,
            stage_id_pc_o => stage_id_pc, stage_ex_pc_o => stage_ex_pc,
            hazard_stall_o => hazard_stall, hazard_flush_o => hazard_flush,
            vreg_debug_lane0_o => vreg_l0, vreg_debug_lane1_o => vreg_l1,
            vreg_debug_lane2_o => vreg_l2, vreg_debug_lane3_o => vreg_l3,
            vreg_sel_i => vreg_sel, valu_result_lane0_o => valu_l0,
            valu_result_lane1_o => valu_l1, valu_result_lane2_o => valu_l2,
            valu_result_lane3_o => valu_l3,
            alu_carry_debug_o => alu_carry, alu_overflow_debug_o => alu_overflow,
            valu_carry_debug_o => valu_carry, valu_overflow_debug_o => valu_ovf
        );
    imem_data  <= IMEM(to_integer(unsigned(imem_addr(6 downto 2))));
    dmem_rdata <= dmem(to_integer(unsigned(dmem_addr(6 downto 2))));
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    process
        variable cycles, flushes, stalls : integer := 0;
        variable sum_lanes : integer := 0;
    begin
        reset <= '1'; wait for 2 * CLK_PERIOD; reset <= '0';
        for c in 1 to 100 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            cycles := cycles + 1;
            if hazard_flush = '1' then flushes := flushes + 1; end if;
            if hazard_stall = '1' then stalls := stalls + 1; end if;
            reg_sel <= "00110"; wait for 1 ns; -- x6 (done)
            if to_integer(signed(reg_debug)) = 1 then
                exit;
            end if;
        end loop;
        vreg_sel <= "00101"; wait for 1 ns; -- v5 = [64, 64, 64, 64]
        sum_lanes := to_integer(signed(vreg_l0)) + to_integer(signed(vreg_l1)) +
                     to_integer(signed(vreg_l2)) + to_integer(signed(vreg_l3));
        assert to_integer(signed(vreg_l0)) = 64 and sum_lanes = 256
            report "FAIL SIMD bench sum=" & integer'image(sum_lanes) severity failure;
        report "BENCH_SIMD_16: cycles=" & integer'image(cycles) &
               " instrs=25 flushes=" & integer'image(flushes) &
               " stalls=" & integer'image(stalls) &
               " lane0=64 sum_4lanes=" & integer'image(sum_lanes) severity note;
        sim_done <= true;
        wait;
    end process;
end architecture sim;
