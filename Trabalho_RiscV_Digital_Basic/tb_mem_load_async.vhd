library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Testbench autoverificavel para carga assincrona de IMEM e DMEM via mem_load_mux
entity tb_mem_load_async is
end entity tb_mem_load_async;

architecture sim of tb_mem_load_async is
    constant CLK_PERIOD : time := 10 ns;

    signal clk          : std_logic := '0';
    signal reset        : std_logic := '1';
    signal load_enable  : std_logic := '1';

    -- Barramentos da CPU
    signal imem_addr    : std_logic_vector(31 downto 0);
    signal imem_data    : std_logic_vector(31 downto 0);
    signal dmem_addr    : std_logic_vector(31 downto 0);
    signal dmem_wdata   : std_logic_vector(31 downto 0);
    signal dmem_rdata   : std_logic_vector(31 downto 0);
    signal dmem_we      : std_logic;

    -- Sinais externos de carga assincrona (IMEM e DMEM)
    signal ext_imem_addr  : std_logic_vector(7 downto 0)  := (others => '0');
    signal ext_imem_wdata : std_logic_vector(31 downto 0) := (others => '0');
    signal ext_imem_we    : std_logic := '0';
    signal ext_imem_clk   : std_logic := '0';

    signal ext_dmem_addr  : std_logic_vector(7 downto 0)  := (others => '0');
    signal ext_dmem_wdata : std_logic_vector(31 downto 0) := (others => '0');
    signal ext_dmem_we    : std_logic := '0';
    signal ext_dmem_clk   : std_logic := '0';

    -- Sinais multiplexados que chegam as memorias
    signal imem_mux_addr  : std_logic_vector(7 downto 0);
    signal imem_mux_wdata : std_logic_vector(31 downto 0);
    signal imem_mux_we    : std_logic;
    signal imem_mux_clk   : std_logic;

    signal dmem_mux_addr  : std_logic_vector(7 downto 0);
    signal dmem_mux_wdata : std_logic_vector(31 downto 0);
    signal dmem_mux_we    : std_logic;
    signal dmem_mux_clk   : std_logic;

    -- Debug CPU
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

    constant NOP_INS  : std_logic_vector(31 downto 0) := x"00000013";
    constant OP_REG   : std_logic_vector(6 downto 0) := "0110011";
    constant OP_IMM   : std_logic_vector(6 downto 0) := "0010011";
    constant OP_LOAD  : std_logic_vector(6 downto 0) := "0000011";
    constant OP_STORE : std_logic_vector(6 downto 0) := "0100011";

    type mem_t is array (0 to 255) of std_logic_vector(31 downto 0);
    signal imem : mem_t := (others => NOP_INS);
    signal dmem : mem_t := (others => (others => '0'));
    signal sim_done : boolean := false;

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

begin

    dut : entity work.riscv_cpu
        port map (
            clk_i                => clk,
            reset_i              => reset,
            load_enable_i        => load_enable,
            imem_addr_o          => imem_addr,
            imem_data_i          => imem_data,
            dmem_addr_o          => dmem_addr,
            dmem_wdata_o         => dmem_wdata,
            dmem_rdata_i         => dmem_rdata,
            dmem_we_o            => dmem_we,
            pc_debug_o           => pc_debug,
            instr_debug_o        => instr_debug,
            alu_result_debug_o   => alu_debug,
            reg_debug_o          => reg_debug,
            reg_sel_i            => reg_sel,
            stage_if_pc_o        => stage_if_pc,
            stage_id_pc_o        => stage_id_pc,
            stage_ex_pc_o        => stage_ex_pc,
            hazard_stall_o       => hazard_stall,
            hazard_flush_o       => hazard_flush,
            alu_carry_debug_o    => alu_carry,
            alu_overflow_debug_o => alu_overflow
        );

    U_IMEM_MUX : entity work.mem_load_mux
        port map (
            load_enable_i => load_enable,
            cpu_addr_i    => imem_addr(9 downto 2),
            cpu_wdata_i   => (others => '0'),
            cpu_we_i      => '0',
            cpu_clk_i     => '0',
            ext_addr_i    => ext_imem_addr,
            ext_wdata_i   => ext_imem_wdata,
            ext_we_i      => ext_imem_we,
            ext_clk_i     => ext_imem_clk,
            ram_addr_o    => imem_mux_addr,
            ram_wdata_o   => imem_mux_wdata,
            ram_we_o      => imem_mux_we,
            ram_clk_o     => imem_mux_clk
        );

    U_DMEM_MUX : entity work.mem_load_mux
        port map (
            load_enable_i => load_enable,
            cpu_addr_i    => dmem_addr(9 downto 2),
            cpu_wdata_i   => dmem_wdata,
            cpu_we_i      => dmem_we,
            cpu_clk_i     => clk,
            ext_addr_i    => ext_dmem_addr,
            ext_wdata_i   => ext_dmem_wdata,
            ext_we_i      => ext_dmem_we,
            ext_clk_i     => ext_dmem_clk,
            ram_addr_o    => dmem_mux_addr,
            ram_wdata_o   => dmem_mux_wdata,
            ram_we_o      => dmem_mux_we,
            ram_clk_o     => dmem_mux_clk
        );

    -- Leitura combinacional e escrita sincronizada ao clock selecionado pelo mux
    imem_data  <= imem(to_integer(unsigned(imem_mux_addr)));
    dmem_rdata <= dmem(to_integer(unsigned(dmem_mux_addr)));

    process(imem_mux_clk)
    begin
        if rising_edge(imem_mux_clk) then
            if imem_mux_we = '1' then
                imem(to_integer(unsigned(imem_mux_addr))) <= imem_mux_wdata;
            end if;
        end if;
    end process;

    process(dmem_mux_clk)
    begin
        if rising_edge(dmem_mux_clk) then
            if dmem_mux_we = '1' then
                dmem(to_integer(unsigned(dmem_mux_addr))) <= dmem_mux_wdata;
            end if;
        end if;
    end process;

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    process
        variable pc_before_pause : std_logic_vector(31 downto 0);
        variable reload_idx      : integer;

        procedure write_imem(word_addr : integer; word_val : std_logic_vector(31 downto 0)) is
        begin
            ext_imem_addr  <= std_logic_vector(to_unsigned(word_addr, 8));
            ext_imem_wdata <= word_val;
            ext_imem_we    <= '1';
            wait for 2 ns;
            ext_imem_clk   <= '1';
            wait for 2 ns;
            ext_imem_clk   <= '0';
            ext_imem_we    <= '0';
            wait for 2 ns;
        end procedure;

        procedure write_dmem(word_addr : integer; word_val : std_logic_vector(31 downto 0)) is
        begin
            ext_dmem_addr  <= std_logic_vector(to_unsigned(word_addr, 8));
            ext_dmem_wdata <= word_val;
            ext_dmem_we    <= '1';
            wait for 2 ns;
            ext_dmem_clk   <= '1';
            wait for 2 ns;
            ext_dmem_clk   <= '0';
            ext_dmem_we    <= '0';
            wait for 2 ns;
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
        -- 1. Reset + Carga inicial assincrona de DMEM e IMEM durante load_enable = '1'
        reset       <= '1';
        load_enable <= '1';
        wait for CLK_PERIOD;

        write_dmem(0, std_logic_vector(to_signed(42, 32))); -- DMEM[0] = 42

        write_imem(0, enc_i(0,  0, "010", 1, OP_LOAD));               -- lw   x1, 0(x0) (=42)
        write_imem(1, enc_r("0000000", 1, 1, "000", 2, OP_REG));      -- add  x2, x1, x1 (=84, load-use)
        write_imem(2, enc_s(4,  2, 0, "010", OP_STORE));              -- sw   x2, 4(x0) (DMEM[1]=84)
        write_imem(3, enc_i(10, 0, "000", 3, OP_IMM));                -- addi x3, x0, 10
        write_imem(4, enc_i(5,  3, "000", 4, OP_IMM));                -- addi x4, x3, 5 (=15)

        -- 2. Liberar CPU para execucao parcial (pausar com instrucoes ativas em voo no pipeline)
        wait until falling_edge(clk);
        reset       <= '0';
        load_enable <= '0';

        for cyc in 1 to 6 loop
            wait until rising_edge(clk);
        end loop;

        -- 3. Pausar na borda de descida com add(MEM/WB), sw(EX/MEM), addi(ID/EX/IF/ID) em voo
        wait until falling_edge(clk);
        load_enable     <= '1';
        pc_before_pause := pc_debug;

        for p in 1 to 4 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            assert pc_debug = pc_before_pause
                report "FAIL pause: PC moved during load_enable=1"
                severity failure;
            assert to_integer(signed(dmem(1))) = 0
                report "FAIL pause: sw escreveu na DMEM durante load_enable=1"
                severity failure;
        end loop;

        reload_idx := to_integer(unsigned(pc_before_pause(9 downto 2)));
        write_dmem(2, std_logic_vector(to_signed(777, 32))); -- DMEM[2] = 777
        write_imem(reload_idx,     enc_i(8,  0, "010", 5, OP_LOAD)); -- lw   x5, 8(x0) (=777)
        write_imem(reload_idx + 1, enc_i(23, 5, "000", 6, OP_IMM));  -- addi x6, x5, 23 (=800)

        -- 4. Retomar execucao e testar protecao contra escrita externa com load_enable = '0'
        wait until falling_edge(clk);
        load_enable <= '0';

        for cyc in 1 to 14 loop
            wait until rising_edge(clk);
        end loop;
        wait for 1 ns;

        -- Pulsos externos com load_enable='0' devem ser bloqueados pelo mem_load_mux
        write_imem(0, x"DEADBEEF");
        write_dmem(0, x"DEADBEEF");
        assert imem(0) /= x"DEADBEEF"
            report "FAIL isolation: IMEM sobrescrita com load_enable=0" severity failure;
        assert to_integer(signed(dmem(0))) = 42
            report "FAIL isolation: DMEM sobrescrita com load_enable=0" severity failure;

        check_reg(1, 42,  "initial lw preserved");
        check_reg(2, 84,  "initial add preserved");
        check_reg(3, 10,  "initial addi preserved");
        check_reg(4, 15,  "initial addi dep preserved");
        check_reg(5, 777, "reloaded lw from async DMEM");
        check_reg(6, 800, "reloaded addi after async IMEM load");

        assert to_integer(signed(dmem(1))) = 84
            report "FAIL DMEM[1] expected 84" severity failure;
        assert to_integer(signed(dmem(2))) = 777
            report "FAIL DMEM[2] expected 777" severity failure;

        report "PASS_MEM_LOAD_BASIC: Async IMEM and DMEM load via mem_load_mux with pause/resume VERIFIED!"
            severity note;

        sim_done <= true;
        wait;
    end process;

end architecture sim;
