library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Benchmark escalar: calcula y = (a + b) << 1 para 16 elementos em laco
entity tb_bench_scalar is
end entity tb_bench_scalar;

architecture sim of tb_bench_scalar is
    constant CLK_PERIOD : time := 10 ns;
    signal clk, reset, load_enable : std_logic := '0';
    signal imem_addr, imem_data, dmem_addr, dmem_wdata, dmem_rdata : std_logic_vector(31 downto 0);
    signal dmem_we, hazard_stall, hazard_flush, alu_carry, alu_overflow : std_logic;
    signal pc_debug, instr_debug, alu_debug, reg_debug : std_logic_vector(31 downto 0);
    signal stage_if_pc, stage_id_pc, stage_ex_pc : std_logic_vector(31 downto 0);
    signal reg_sel : std_logic_vector(4 downto 0) := (others => '0');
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

    constant OP_REG : std_logic_vector(6 downto 0) := "0110011";
    constant OP_IMM : std_logic_vector(6 downto 0) := "0010011";
    constant OP_BR  : std_logic_vector(6 downto 0) := "1100011";
    constant NOP    : std_logic_vector(31 downto 0) := x"00000013";

    -- Programa: 16 iteracoes de y = (a + b) << 1, acumulando em x5
    constant IMEM : mem_t := (
        0 => enc_i(5,  0, "000", 1, OP_IMM),           -- addi x1, x0, 5   (a = 5)
        1 => enc_i(3,  0, "000", 2, OP_IMM),           -- addi x2, x0, 3   (b = 3)
        2 => enc_i(16, 0, "000", 3, OP_IMM),           -- addi x3, x0, 16  (count = 16)
        3 => enc_i(0,  0, "000", 5, OP_IMM),           -- addi x5, x0, 0   (acc = 0)
        -- LOOP (PC = 16 = word 4):
        4 => enc_r("0000000", 2, 1, "000", 4, OP_REG), -- add  x4, x1, x2  (8)
        5 => enc_i(1,  4, "001", 4, OP_IMM),           -- slli x4, x4, 1   (16)
        6 => enc_r("0000000", 4, 5, "000", 5, OP_REG), -- add  x5, x5, x4  (acc += 16)
        7 => enc_i(-1, 3, "000", 3, OP_IMM),           -- addi x3, x3, -1  (count--)
        8 => enc_b(-16, 0, 3, "001", OP_BR),           -- bne  x3, x0, -16 (volta p/ word 4)
        9 => enc_i(1,  0, "000", 6, OP_IMM),           -- addi x6, x0, 1   (done flag)
        others => NOP
    );
    signal dmem : mem_t := (others => (others => '0'));
begin
    dut : entity work.riscv_cpu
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
            alu_carry_debug_o => alu_carry, alu_overflow_debug_o => alu_overflow
        );
    imem_data  <= IMEM(to_integer(unsigned(imem_addr(6 downto 2))));
    dmem_rdata <= dmem(to_integer(unsigned(dmem_addr(6 downto 2))));
    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    process
        variable cycles, flushes, stalls : integer := 0;
        variable acc_val : integer := 0;
    begin
        reset <= '1'; wait for 2 * CLK_PERIOD; reset <= '0';
        for c in 1 to 200 loop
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
        reg_sel <= "00101"; wait for 1 ns; -- x5 (acc = 16 * 16 = 256)
        acc_val := to_integer(signed(reg_debug));
        assert acc_val = 256 report "FAIL scalar bench acc=" & integer'image(acc_val) severity failure;
        report "BENCH_SCALAR_16: cycles=" & integer'image(cycles) &
               " instrs=85 flushes=" & integer'image(flushes) &
               " stalls=" & integer'image(stalls) &
               " acc=" & integer'image(acc_val) severity note;
        sim_done <= true;
        wait;
    end process;
end architecture sim;
