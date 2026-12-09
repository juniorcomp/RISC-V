library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_riscv_basic is
end entity tb_riscv_basic;

architecture sim of tb_riscv_basic is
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
    signal alu_carry    : std_logic;
    signal alu_overflow : std_logic;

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

    function enc_b(imm : integer; rs2, rs1 : integer;
                   f3 : std_logic_vector(2 downto 0);
                   op : std_logic_vector(6 downto 0)) return std_logic_vector is
        variable v : std_logic_vector(12 downto 0);
    begin
        v := std_logic_vector(to_signed(imm, 13));
        return v(12) & v(10 downto 5) & std_logic_vector(to_unsigned(rs2, 5)) &
               std_logic_vector(to_unsigned(rs1, 5)) & f3 & v(4 downto 1) & v(11) & op;
    end function;

    function enc_u(imm20 : integer; rd : integer;
                   op : std_logic_vector(6 downto 0)) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(imm20, 20)) &
               std_logic_vector(to_unsigned(rd, 5)) & op;
    end function;

    function enc_j(imm : integer; rd : integer;
                   op : std_logic_vector(6 downto 0)) return std_logic_vector is
        variable v : std_logic_vector(20 downto 0);
    begin
        v := std_logic_vector(to_signed(imm, 21));
        return v(20) & v(10 downto 1) & v(11) & v(19 downto 12) &
               std_logic_vector(to_unsigned(rd, 5)) & op;
    end function;

    constant OP_REG   : std_logic_vector(6 downto 0) := "0110011";
    constant OP_IMM   : std_logic_vector(6 downto 0) := "0010011";
    constant OP_LOAD  : std_logic_vector(6 downto 0) := "0000011";
    constant OP_STORE : std_logic_vector(6 downto 0) := "0100011";
    constant OP_BR    : std_logic_vector(6 downto 0) := "1100011";
    constant OP_LUI   : std_logic_vector(6 downto 0) := "0110111";
    constant OP_AUIPC : std_logic_vector(6 downto 0) := "0010111";
    constant OP_JAL   : std_logic_vector(6 downto 0) := "1101111";
    constant OP_JALR  : std_logic_vector(6 downto 0) := "1100111";
    constant NOP_INS  : std_logic_vector(31 downto 0) := x"00000013";

    constant IMEM : mem_t := (
        0  => enc_i(10,  0, "000",  1, OP_IMM),               -- addi x1, x0, 10
        1  => enc_i(3,   0, "000",  2, OP_IMM),               -- addi x2, x0, 3
        2  => enc_r("0000000", 2, 1, "000", 3, OP_REG),       -- add  x3, x1, x2 (=13, EX+MEM fwd)
        3  => enc_r("0100000", 2, 3, "000", 4, OP_REG),       -- sub  x4, x3, x2 (=10, EX fwd)
        4  => enc_r("0000000", 1, 3, "111", 5, OP_REG),       -- and  x5, x3, x1 (=8)
        5  => enc_i(6,   3, "111",  6, OP_IMM),               -- andi x6, x3, 6  (=4)
        6  => enc_r("0000000", 2, 1, "110", 7, OP_REG),       -- or   x7, x1, x2 (=11)
        7  => enc_i(4,   2, "110",  8, OP_IMM),               -- ori  x8, x2, 4  (=7)
        8  => enc_r("0000000", 2, 1, "100", 9, OP_REG),       -- xor  x9, x1, x2 (=9)
        9  => enc_i(15,  1, "100", 10, OP_IMM),               -- xori x10, x1, 15 (=5)
        10 => enc_r("0000000", 2, 2, "001", 11, OP_REG),      -- sll  x11, x2, x2 (=24)
        11 => enc_i(2,   1, "001", 12, OP_IMM),               -- slli x12, x1, 2  (=40)
        12 => enc_r("0000000", 2, 12, "101", 13, OP_REG),     -- srl  x13, x12, x2 (=5)
        13 => enc_i(1,  12, "101", 14, OP_IMM),               -- srli x14, x12, 1  (=20)
        14 => enc_u(1,  15, OP_LUI),                          -- lui  x15, 1 (=0x1000)
        15 => enc_u(1,  16, OP_AUIPC),                        -- auipc x16, 1 (=0x103C, PC=60)
        16 => enc_s(0,   3, 0, "010", OP_STORE),              -- sw   x3, 0(x0) (RAM[0]=13)
        17 => enc_i(0,   0, "010", 17, OP_LOAD),              -- lw   x17, 0(x0) (=13)
        18 => enc_r("0000000", 2, 17, "000", 18, OP_REG),     -- add  x18, x17, x2 (=16, LOAD-USE!)
        19 => enc_b(8,   2, 1, "000", OP_BR),                 -- beq  x1, x2, +8 (not taken)
        20 => enc_b(8,   4, 1, "000", OP_BR),                 -- beq  x1, x4, +8 (taken -> PC=22)
        21 => enc_i(99,  0, "000", 19, OP_IMM),               -- FLUSHED (x19 must stay 0)
        22 => enc_b(8,   2, 1, "001", OP_BR),                 -- bne  x1, x2, +8 (taken -> PC=24)
        23 => enc_i(88,  0, "000", 20, OP_IMM),               -- FLUSHED (x20 must stay 0)
        24 => enc_j(8,  21, OP_JAL),                          -- jal  x21, +8 (x21=100, -> PC=26)
        25 => enc_i(77,  0, "000", 22, OP_IMM),               -- FLUSHED (x22 must stay 0)
        26 => enc_i(116, 0, "000", 23, OP_IMM),               -- addi x23, x0, 116 (word 29)
        27 => enc_i(0,  23, "000", 24, OP_JALR),              -- jalr x24, x23, 0 (x24=112, -> PC=29)
        28 => enc_i(66,  0, "000", 25, OP_IMM),               -- FLUSHED (x25 must stay 0)
        29 => enc_i(42,  0, "000",  0, OP_IMM),               -- addi x0, x0, 42 (x0 stays 0)
        30 => enc_i(123, 0, "000", 26, OP_IMM),               -- addi x26, x0, 123 (pause test)
        others => NOP_INS
    );

    signal dmem : mem_t := (others => (others => '0'));
    signal sim_done : boolean := false;
begin
    dut : entity work.riscv_cpu
        port map (
            clk_i              => clk,
            reset_i            => reset,
            load_enable_i      => load_enable,
            imem_addr_o        => imem_addr,
            imem_data_i        => imem_data,
            dmem_addr_o        => dmem_addr,
            dmem_wdata_o       => dmem_wdata,
            dmem_rdata_i       => dmem_rdata,
            dmem_we_o          => dmem_we,
            pc_debug_o         => pc_debug,
            instr_debug_o      => instr_debug,
            alu_result_debug_o => alu_debug,
            reg_debug_o        => reg_debug,
            reg_sel_i          => reg_sel,
            stage_if_pc_o      => stage_if_pc,
            stage_id_pc_o      => stage_id_pc,
            stage_ex_pc_o      => stage_ex_pc,
            hazard_stall_o       => hazard_stall,
            hazard_flush_o       => hazard_flush,
            alu_carry_debug_o    => alu_carry,
            alu_overflow_debug_o => alu_overflow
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
        variable flush_cnt : integer := 0;
        variable pc_before_pause : std_logic_vector(31 downto 0);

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
        -- Reset assincrono
        reset <= '1';
        load_enable <= '0';
        wait for 2 * CLK_PERIOD;
        reset <= '0';

        -- Executa 40 ciclos contando stalls/flushes e testando pausa no ciclo 34
        for cyc in 1 to 55 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            if hazard_stall = '1' then stall_cnt := stall_cnt + 1; end if;
            if hazard_flush = '1' then flush_cnt := flush_cnt + 1; end if;

            -- Traço ciclo a ciclo na janela de load-use stall e branch flush (ciclos 17 a 26)
            if cyc >= 17 and cyc <= 26 then
                report "TRACE_BASIC cyc=" & integer'image(cyc) &
                       " IF_PC=" & integer'image(to_integer(unsigned(stage_if_pc))) &
                       " ID_PC=" & integer'image(to_integer(unsigned(stage_id_pc))) &
                       " EX_PC=" & integer'image(to_integer(unsigned(stage_ex_pc))) &
                       " ALU=" & integer'image(to_integer(signed(alu_debug))) &
                       " STALL=" & std_logic'image(hazard_stall) &
                       " FLUSH=" & std_logic'image(hazard_flush)
                    severity note;
            end if;

            if cyc = 34 then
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

        -- Verificacao de todas as 21 instrucoes + hazards + pausa
        check_reg(0,  0,    "x0 immutability");
        check_reg(1,  10,   "addi");
        check_reg(2,  3,    "addi");
        check_reg(3,  13,   "add + forwarding");
        check_reg(4,  10,   "sub + forwarding");
        check_reg(5,  8,    "and");
        check_reg(6,  4,    "andi");
        check_reg(7,  11,   "or");
        check_reg(8,  7,    "ori");
        check_reg(9,  9,    "xor");
        check_reg(10, 5,    "xori");
        check_reg(11, 24,   "sll");
        check_reg(12, 40,   "slli");
        check_reg(13, 5,    "srl");
        check_reg(14, 20,   "srli");
        check_reg(15, 4096, "lui");
        check_reg(16, 4156, "auipc (0x103C)");
        check_reg(17, 13,   "lw");
        check_reg(18, 16,   "load-use stall + add");
        check_reg(19, 0,    "beq flush");
        check_reg(20, 0,    "bne flush");
        check_reg(21, 100,  "jal link");
        check_reg(22, 0,    "jal flush");
        check_reg(24, 112,  "jalr link");
        check_reg(25, 0,    "jalr flush");
        check_reg(26, 123,  "pause/resume WB");

        assert to_integer(signed(dmem(0))) = 13
            report "FAIL sw: RAM[0] != 13" severity failure;
        assert stall_cnt >= 1
            report "FAIL hazard_stall never asserted" severity failure;
        assert flush_cnt >= 4
            report "FAIL hazard_flush expected >= 4, got " & integer'image(flush_cnt) severity failure;

        report "PASS_BASIC: All 21 RV32I instructions, forwarding, load-use stall (stalls=" &
               integer'image(stall_cnt) & "), branch/jump flush (flushes=" &
               integer'image(flush_cnt) & "), reset, and load_enable pause VERIFIED!" severity note;

        sim_done <= true;
        wait;
    end process;
end architecture sim;
