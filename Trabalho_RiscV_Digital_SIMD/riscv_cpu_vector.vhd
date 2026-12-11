-- =============================================================================
-- RISC-V CPU Top-Level - Pipeline de 5 estágios (RV32I + Extensão Vetorial)
-- Integra todos os componentes da CPU, incluindo datapath vetorial
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity riscv_cpu_vector is
    port (
        clk_i           : in  std_logic;
        reset_i         : in  std_logic;
        load_enable_i   : in  std_logic;  -- Durante carga de memória, CPU pausa
        
        -- Interface com Memória de Instruções (ROM)
        imem_addr_o     : out std_logic_vector(31 downto 0);
        imem_data_i     : in  std_logic_vector(31 downto 0);
        
        -- Interface com Memória de Dados (RAM)
        dmem_addr_o     : out std_logic_vector(31 downto 0);
        dmem_wdata_o    : out std_logic_vector(31 downto 0);
        dmem_rdata_i    : in  std_logic_vector(31 downto 0);
        dmem_we_o       : out std_logic;
        
        -- Debug outputs escalares
        pc_debug_o      : out std_logic_vector(31 downto 0);
        instr_debug_o   : out std_logic_vector(31 downto 0);
        alu_result_debug_o : out std_logic_vector(31 downto 0);
        reg_debug_o     : out std_logic_vector(31 downto 0);
        reg_sel_i       : in  std_logic_vector(4 downto 0);
        stage_if_pc_o   : out std_logic_vector(31 downto 0);
        stage_id_pc_o   : out std_logic_vector(31 downto 0);
        stage_ex_pc_o   : out std_logic_vector(31 downto 0);
        hazard_stall_o  : out std_logic;
        hazard_flush_o  : out std_logic;
        
        -- Debug outputs vetoriais (4 lanes de 32 bits cada, para compatibilidade com Digital)
        vreg_debug_lane0_o  : out std_logic_vector(31 downto 0);  -- Lane 0 do vreg selecionado
        vreg_debug_lane1_o  : out std_logic_vector(31 downto 0);  -- Lane 1 do vreg selecionado
        vreg_debug_lane2_o  : out std_logic_vector(31 downto 0);  -- Lane 2 do vreg selecionado
        vreg_debug_lane3_o  : out std_logic_vector(31 downto 0);  -- Lane 3 do vreg selecionado
        vreg_sel_i          : in  std_logic_vector(4 downto 0);   -- Seleção de vreg
        valu_result_lane0_o : out std_logic_vector(31 downto 0);  -- Lane 0 do resultado VALU
        valu_result_lane1_o : out std_logic_vector(31 downto 0);  -- Lane 1 do resultado VALU
        valu_result_lane2_o   : out std_logic_vector(31 downto 0);  -- Lane 2 do resultado VALU
        valu_result_lane3_o   : out std_logic_vector(31 downto 0);  -- Lane 3 do resultado VALU
        -- Debug de carry e overflow da ALU escalar e da VALU (4 lanes)
        alu_carry_debug_o     : out std_logic;
        alu_overflow_debug_o  : out std_logic;
        valu_carry_debug_o    : out std_logic_vector(3 downto 0);
        valu_overflow_debug_o : out std_logic_vector(3 downto 0)
    );
end entity riscv_cpu_vector;

architecture rtl of riscv_cpu_vector is

    -- =========================================================================
    -- Sinais do Estágio IF (Instruction Fetch)
    -- =========================================================================
    signal if_pc          : std_logic_vector(31 downto 0);
    signal if_pc_plus4    : std_logic_vector(31 downto 0);
    signal if_instruction : std_logic_vector(31 downto 0);
    
    -- =========================================================================
    -- Sinais do Registrador IF/ID
    -- =========================================================================
    signal id_pc          : std_logic_vector(31 downto 0);
    signal id_pc_plus4    : std_logic_vector(31 downto 0);
    signal id_instruction : std_logic_vector(31 downto 0);
    
    -- =========================================================================
    -- Sinais do Estágio ID (Instruction Decode) - Escalares
    -- =========================================================================
    signal id_opcode      : std_logic_vector(6 downto 0);
    signal id_rd          : std_logic_vector(4 downto 0);
    signal id_funct3      : std_logic_vector(2 downto 0);
    signal id_rs1         : std_logic_vector(4 downto 0);
    signal id_rs2         : std_logic_vector(4 downto 0);
    signal id_funct7      : std_logic_vector(6 downto 0);
    signal id_imm         : std_logic_vector(31 downto 0);
    signal id_instr_type  : std_logic_vector(2 downto 0);
    signal id_rs1_data    : std_logic_vector(31 downto 0);
    signal id_rs2_data    : std_logic_vector(31 downto 0);
    signal id_reg_write   : std_logic;
    signal id_mem_to_reg  : std_logic;
    signal id_mem_write   : std_logic;
    signal id_mem_read    : std_logic;
    signal id_alu_src     : std_logic;
    signal id_alu_ctrl    : std_logic_vector(3 downto 0);
    signal id_branch      : std_logic;
    signal id_jump        : std_logic;
    signal id_auipc       : std_logic;
    signal id_jalr        : std_logic;
    signal id_lui         : std_logic;
    
    -- Sinais de controle vetoriais do ID
    signal id_ctrl_is_vector : std_logic;
    signal id_vreg_write  : std_logic;
    signal id_valu_ctrl   : std_logic_vector(3 downto 0);
    signal id_valu_src    : std_logic;
    signal id_vauipc      : std_logic;
    signal id_vec_size    : std_logic_vector(1 downto 0);
    
    -- Dados vetoriais do ID
    signal id_vs1_data    : std_logic_vector(127 downto 0);
    signal id_vs2_data    : std_logic_vector(127 downto 0);
    
    -- =========================================================================
    -- Sinais do Registrador ID/EX - Escalares
    -- =========================================================================
    signal ex_pc          : std_logic_vector(31 downto 0);
    signal ex_pc_plus4    : std_logic_vector(31 downto 0);
    signal ex_rs1_data    : std_logic_vector(31 downto 0);
    signal ex_rs2_data    : std_logic_vector(31 downto 0);
    signal ex_imm         : std_logic_vector(31 downto 0);
    signal ex_rs1_addr    : std_logic_vector(4 downto 0);
    signal ex_rs2_addr    : std_logic_vector(4 downto 0);
    signal ex_rd_addr     : std_logic_vector(4 downto 0);
    signal ex_funct3      : std_logic_vector(2 downto 0);
    signal ex_reg_write   : std_logic;
    signal ex_mem_to_reg  : std_logic;
    signal ex_mem_write   : std_logic;
    signal ex_mem_read    : std_logic;
    signal ex_alu_src     : std_logic;
    signal ex_alu_ctrl    : std_logic_vector(3 downto 0);
    signal ex_branch      : std_logic;
    signal ex_jump        : std_logic;
    signal ex_auipc       : std_logic;
    signal ex_jalr        : std_logic;
    signal ex_lui         : std_logic;
    
    -- Sinais vetoriais do ID/EX
    signal ex_vs1_data    : std_logic_vector(127 downto 0);
    signal ex_vs2_data    : std_logic_vector(127 downto 0);
    signal ex_is_vector   : std_logic;
    signal ex_vreg_write  : std_logic;
    signal ex_valu_ctrl   : std_logic_vector(3 downto 0);
    signal ex_valu_src    : std_logic;
    signal ex_vauipc      : std_logic;
    signal ex_vec_size    : std_logic_vector(1 downto 0);
    
    -- =========================================================================
    -- Sinais do Estágio EX (Execute) - Escalares
    -- =========================================================================
    signal ex_alu_a       : std_logic_vector(31 downto 0);
    signal ex_alu_b       : std_logic_vector(31 downto 0);
    signal ex_alu_result  : std_logic_vector(31 downto 0);
    signal ex_alu_zero    : std_logic;
    signal ex_alu_carry   : std_logic;
    signal ex_alu_overflow : std_logic;
    signal ex_branch_taken: std_logic;
    signal ex_target_addr : std_logic_vector(31 downto 0);
    signal ex_forward_a   : std_logic_vector(1 downto 0);
    signal ex_forward_b   : std_logic_vector(1 downto 0);
    signal ex_rs1_forwarded : std_logic_vector(31 downto 0);
    signal ex_rs2_forwarded : std_logic_vector(31 downto 0);
    
    -- Sinais vetoriais do EX
    signal ex_valu_a      : std_logic_vector(127 downto 0);
    signal ex_valu_b      : std_logic_vector(127 downto 0);
    signal ex_valu_result : std_logic_vector(127 downto 0);
    signal ex_vforward_a  : std_logic_vector(1 downto 0);
    signal ex_vforward_b  : std_logic_vector(1 downto 0);
    signal ex_vs1_forwarded : std_logic_vector(127 downto 0);
    signal ex_vs2_forwarded : std_logic_vector(127 downto 0);
    signal ex_vcarry      : std_logic_vector(3 downto 0);
    signal ex_voverflow   : std_logic_vector(3 downto 0);
    
    -- =========================================================================
    -- Sinais do Registrador EX/MEM - Escalares
    -- =========================================================================
    signal mem_pc_plus4   : std_logic_vector(31 downto 0);
    signal mem_alu_result : std_logic_vector(31 downto 0);
    signal mem_rs2_data   : std_logic_vector(31 downto 0);
    signal mem_rd_addr    : std_logic_vector(4 downto 0);
    signal mem_zero       : std_logic;
    signal mem_reg_write  : std_logic;
    signal mem_mem_to_reg : std_logic;
    signal mem_mem_write  : std_logic;
    signal mem_mem_read   : std_logic;
    signal mem_branch     : std_logic;
    signal mem_jump       : std_logic;
    
    -- Sinais vetoriais do EX/MEM
    signal mem_valu_result : std_logic_vector(127 downto 0);
    signal mem_vrd_addr    : std_logic_vector(4 downto 0);
    signal mem_is_vector   : std_logic;
    signal mem_vreg_write  : std_logic;
    
    -- =========================================================================
    -- Sinais do Estágio MEM (Memory Access)
    -- =========================================================================
    signal mem_read_data  : std_logic_vector(31 downto 0);
    
    -- =========================================================================
    -- Sinais do Registrador MEM/WB - Escalares
    -- =========================================================================
    signal wb_pc_plus4    : std_logic_vector(31 downto 0);
    signal wb_alu_result  : std_logic_vector(31 downto 0);
    signal wb_mem_data    : std_logic_vector(31 downto 0);
    signal wb_rd_addr     : std_logic_vector(4 downto 0);
    signal wb_reg_write   : std_logic;
    signal regfile_we     : std_logic; -- Bloqueia apenas a escrita durante a pausa
    signal wb_mem_to_reg  : std_logic;
    signal wb_jump        : std_logic;
    
    -- Sinais vetoriais do MEM/WB
    signal wb_valu_result : std_logic_vector(127 downto 0);
    signal wb_vrd_addr    : std_logic_vector(4 downto 0);
    signal wb_vreg_write  : std_logic;
    signal vregfile_we    : std_logic;
    
    -- =========================================================================
    -- Sinais do Estágio WB (Write Back)
    -- =========================================================================
    signal wb_write_data  : std_logic_vector(31 downto 0);
    
    -- =========================================================================
    -- Sinais de Controle de Hazards
    -- =========================================================================
    signal stall_if       : std_logic;
    signal stall_id       : std_logic;
    signal flush_id       : std_logic;
    signal flush_ex       : std_logic;
    signal hazard_type    : std_logic_vector(1 downto 0);
    
    -- Sinal interno para debug de registradores vetoriais
    signal vreg_debug_internal : std_logic_vector(127 downto 0);

    -- Larguras de subpalavra vetorial (AVX)
    constant VEC_4B  : std_logic_vector(1 downto 0) := "00";
    constant VEC_8B  : std_logic_vector(1 downto 0) := "01";
    constant VEC_16B : std_logic_vector(1 downto 0) := "10";
    constant VEC_32B : std_logic_vector(1 downto 0) := "11";

    -- =========================================================================
    -- Funcao para expansao (broadcast) de imediato conforme vec_size
    -- =========================================================================
    function expand_imm_to_vector(
        imm      : std_logic_vector(31 downto 0);
        vec_size : std_logic_vector(1 downto 0)
    ) return std_logic_vector is
        variable lane32 : std_logic_vector(31 downto 0);
        variable imm4   : std_logic_vector(3 downto 0);
        variable imm8   : std_logic_vector(7 downto 0);
        variable imm16  : std_logic_vector(15 downto 0);
    begin
        case vec_size is
            when VEC_4B => -- 4 bits: replica nibble em 8 subelementos por lane
                imm4   := imm(3 downto 0);
                lane32 := imm4 & imm4 & imm4 & imm4 & imm4 & imm4 & imm4 & imm4;
            when VEC_8B => -- 8 bits: replica byte em 4 subelementos por lane
                imm8   := imm(7 downto 0);
                lane32 := imm8 & imm8 & imm8 & imm8;
            when VEC_16B => -- 16 bits: replica meia-palavra em 2 subelementos por lane
                imm16  := imm(15 downto 0);
                lane32 := imm16 & imm16;
            when others => -- VEC_32B: 32 bits
                lane32 := imm;
        end case;
        return lane32 & lane32 & lane32 & lane32;
    end function;

begin

    -- =========================================================================
    -- Estágio IF: Instruction Fetch
    -- =========================================================================
    
    U_PC : entity work.program_counter
        port map (
            clk_i          => clk_i,
            reset_i        => reset_i,
            stall_i        => stall_if,
            load_enable_i  => load_enable_i,
            branch_taken_i => ex_branch_taken,
            jump_i         => ex_jump,
            target_addr_i  => ex_target_addr,
            pc_o           => if_pc,
            pc_plus4_o     => if_pc_plus4
        );
    
    imem_addr_o    <= if_pc;
    if_instruction <= imem_data_i;
    
    -- =========================================================================
    -- Registrador IF/ID
    -- =========================================================================
    
    U_IF_ID : entity work.if_id_reg
        port map (
            clk_i         => clk_i,
            reset_i       => reset_i,
            stall_i       => stall_id,
            flush_i       => flush_id,
            load_enable_i => load_enable_i,
            pc_i          => if_pc,
            pc_plus4_i    => if_pc_plus4,
            instruction_i => if_instruction,
            pc_o          => id_pc,
            pc_plus4_o    => id_pc_plus4,
            instruction_o => id_instruction
        );
    
    -- =========================================================================
    -- Estágio ID: Instruction Decode
    -- =========================================================================
    
    U_DECODER : entity work.instruction_decoder
        port map (
            instruction_i => id_instruction,
            opcode_o      => id_opcode,
            rd_o          => id_rd,
            funct3_o      => id_funct3,
            rs1_o         => id_rs1,
            rs2_o         => id_rs2,
            funct7_o      => id_funct7,
            imm_o         => id_imm,
            instr_type_o  => id_instr_type,
            is_vector_o   => open
        );
    
    U_CONTROL : entity work.control_unit
        port map (
            opcode_i     => id_opcode,
            funct3_i     => id_funct3,
            funct7_i     => id_funct7,
            reg_write_o  => id_reg_write,
            mem_to_reg_o => id_mem_to_reg,
            mem_write_o  => id_mem_write,
            mem_read_o   => id_mem_read,
            alu_src_o    => id_alu_src,
            alu_ctrl_o   => id_alu_ctrl,
            branch_o     => id_branch,
            jump_o       => id_jump,
            auipc_o      => id_auipc,
            jalr_o       => id_jalr,
            lui_o        => id_lui,
            is_vector_o  => id_ctrl_is_vector,
            vreg_write_o => id_vreg_write,
            valu_ctrl_o  => id_valu_ctrl,
            valu_src_o   => id_valu_src,
            vauipc_o     => id_vauipc,
            vec_size_o   => id_vec_size
        );
    
    -- Banco de registradores escalares
    -- MEM/WB preserva a escrita pendente; o reset do banco permanece independente.
    regfile_we <= wb_reg_write and (not load_enable_i);

    U_REGFILE : entity work.register_file
        port map (
            clk_i       => clk_i,
            reset_i     => reset_i,
            we_i        => regfile_we,
            rs1_addr_i  => id_rs1,
            rs2_addr_i  => id_rs2,
            rd_addr_i   => wb_rd_addr,
            rd_data_i   => wb_write_data,
            rs1_data_o  => id_rs1_data,
            rs2_data_o  => id_rs2_data,
            reg_debug_o => reg_debug_o,
            reg_sel_i   => reg_sel_i
        );
    
    -- Banco de registradores vetoriais
    vregfile_we <= wb_vreg_write and (not load_enable_i);

    U_VREGFILE : entity work.vector_register_file
        port map (
            clk_i        => clk_i,
            reset_i      => reset_i,
            we_i         => vregfile_we,
            vs1_addr_i   => id_rs1,
            vs2_addr_i   => id_rs2,
            vd_addr_i    => wb_vrd_addr,
            vd_data_i    => wb_valu_result,
            vs1_data_o   => id_vs1_data,
            vs2_data_o   => id_vs2_data,
            vreg_debug_o => vreg_debug_internal,
            vreg_sel_i   => vreg_sel_i
        );
    
    -- =========================================================================
    -- Registrador ID/EX (escalar)
    -- =========================================================================
    
    U_ID_EX : entity work.id_ex_reg
        port map (
            clk_i         => clk_i,
            reset_i       => reset_i,
            stall_i       => '0',
            flush_i       => flush_ex,
            load_enable_i => load_enable_i,
            pc_i          => id_pc,
            pc_plus4_i    => id_pc_plus4,
            rs1_data_i    => id_rs1_data,
            rs2_data_i    => id_rs2_data,
            imm_i         => id_imm,
            rs1_addr_i    => id_rs1,
            rs2_addr_i    => id_rs2,
            rd_addr_i     => id_rd,
            funct3_i      => id_funct3,
            reg_write_i   => id_reg_write,
            mem_to_reg_i  => id_mem_to_reg,
            mem_write_i   => id_mem_write,
            mem_read_i    => id_mem_read,
            alu_src_i     => id_alu_src,
            alu_ctrl_i    => id_alu_ctrl,
            branch_i      => id_branch,
            jump_i        => id_jump,
            auipc_i       => id_auipc,
            jalr_i        => id_jalr,
            lui_i         => id_lui,
            pc_o          => ex_pc,
            pc_plus4_o    => ex_pc_plus4,
            rs1_data_o    => ex_rs1_data,
            rs2_data_o    => ex_rs2_data,
            imm_o         => ex_imm,
            rs1_addr_o    => ex_rs1_addr,
            rs2_addr_o    => ex_rs2_addr,
            rd_addr_o     => ex_rd_addr,
            funct3_o      => ex_funct3,
            reg_write_o   => ex_reg_write,
            mem_to_reg_o  => ex_mem_to_reg,
            mem_write_o   => ex_mem_write,
            mem_read_o    => ex_mem_read,
            alu_src_o     => ex_alu_src,
            alu_ctrl_o    => ex_alu_ctrl,
            branch_o      => ex_branch,
            jump_o        => ex_jump,
            auipc_o       => ex_auipc,
            jalr_o        => ex_jalr,
            lui_o         => ex_lui
        );
    
    -- Registrador ID/EX vetorial
    U_ID_EX_V : entity work.id_ex_vreg
        port map (
            clk_i         => clk_i,
            reset_i       => reset_i,
            stall_i       => '0',
            flush_i       => flush_ex,
            load_enable_i => load_enable_i,
            vs1_data_i    => id_vs1_data,
            vs2_data_i    => id_vs2_data,
            is_vector_i   => id_ctrl_is_vector,
            vreg_write_i  => id_vreg_write,
            valu_ctrl_i   => id_valu_ctrl,
            valu_src_i    => id_valu_src,
            vauipc_i      => id_vauipc,
            vec_size_i    => id_vec_size,
            vs1_data_o    => ex_vs1_data,
            vs2_data_o    => ex_vs2_data,
            is_vector_o   => ex_is_vector,
            vreg_write_o  => ex_vreg_write,
            valu_ctrl_o   => ex_valu_ctrl,
            valu_src_o    => ex_valu_src,
            vauipc_o      => ex_vauipc,
            vec_size_o    => ex_vec_size
        );
    
    -- =========================================================================
    -- Estágio EX: Execute
    -- =========================================================================
    
    -- Forwarding escalar
    U_FORWARDING : entity work.forwarding_unit
        port map (
            rs1_ex_i        => ex_rs1_addr,
            rs2_ex_i        => ex_rs2_addr,
            rd_mem_i        => mem_rd_addr,
            reg_write_mem_i => mem_reg_write,
            rd_wb_i         => wb_rd_addr,
            reg_write_wb_i  => wb_reg_write,
            forward_a_o     => ex_forward_a,
            forward_b_o     => ex_forward_b
        );
    
    -- Forwarding vetorial
    U_VFORWARDING : entity work.vector_forwarding_unit
        port map (
            vs1_ex_i         => ex_rs1_addr,
            vs2_ex_i         => ex_rs2_addr,
            is_vector_ex_i   => ex_is_vector,
            vrd_mem_i        => mem_vrd_addr,
            vreg_write_mem_i => mem_vreg_write,
            vrd_wb_i         => wb_vrd_addr,
            vreg_write_wb_i  => wb_vreg_write,
            vforward_a_o     => ex_vforward_a,
            vforward_b_o     => ex_vforward_b
        );
    
    -- Mux de forwarding escalar para operando A
    P_FORWARD_A_MUX : process(ex_forward_a, ex_rs1_data, mem_alu_result, wb_write_data)
    begin
        case ex_forward_a is
            when "01"   => ex_rs1_forwarded <= mem_alu_result;
            when "10"   => ex_rs1_forwarded <= wb_write_data;
            when others => ex_rs1_forwarded <= ex_rs1_data;
        end case;
    end process P_FORWARD_A_MUX;
    
    -- Mux de forwarding escalar para operando B
    P_FORWARD_B_MUX : process(ex_forward_b, ex_rs2_data, mem_alu_result, wb_write_data)
    begin
        case ex_forward_b is
            when "01"   => ex_rs2_forwarded <= mem_alu_result;
            when "10"   => ex_rs2_forwarded <= wb_write_data;
            when others => ex_rs2_forwarded <= ex_rs2_data;
        end case;
    end process P_FORWARD_B_MUX;
    
    -- Mux de forwarding vetorial para operando A
    P_VFORWARD_A_MUX : process(ex_vforward_a, ex_vs1_data, mem_valu_result, wb_valu_result)
    begin
        case ex_vforward_a is
            when "01"   => ex_vs1_forwarded <= mem_valu_result;
            when "10"   => ex_vs1_forwarded <= wb_valu_result;
            when others => ex_vs1_forwarded <= ex_vs1_data;
        end case;
    end process P_VFORWARD_A_MUX;
    
    -- Mux de forwarding vetorial para operando B
    P_VFORWARD_B_MUX : process(ex_vforward_b, ex_vs2_data, mem_valu_result, wb_valu_result)
    begin
        case ex_vforward_b is
            when "01"   => ex_vs2_forwarded <= mem_valu_result;
            when "10"   => ex_vs2_forwarded <= wb_valu_result;
            when others => ex_vs2_forwarded <= ex_vs2_data;
        end case;
    end process P_VFORWARD_B_MUX;
    
    -- Seleção do operando A da ALU escalar
    P_ALU_A_SELECT : process(ex_auipc, ex_lui, ex_pc, ex_rs1_forwarded)
    begin
        if ex_auipc = '1' then
            ex_alu_a <= ex_pc;
        elsif ex_lui = '1' then
            ex_alu_a <= (others => '0');
        else
            ex_alu_a <= ex_rs1_forwarded;
        end if;
    end process P_ALU_A_SELECT;
    
    -- Seleção do operando B da ALU escalar
    ex_alu_b <= ex_imm when ex_alu_src = '1' else ex_rs2_forwarded;
    
    -- ALU escalar
    U_ALU : entity work.alu
        port map (
            a_i        => ex_alu_a,
            b_i        => ex_alu_b,
            alu_ctrl_i => ex_alu_ctrl,
            result_o   => ex_alu_result,
            zero_o     => ex_alu_zero,
            carry_o    => ex_alu_carry,
            overflow_o => ex_alu_overflow
        );
    
    -- Seleção do operando A da VALU
    P_VALU_A_SELECT : process(ex_vauipc, ex_pc, ex_vs1_forwarded)
    begin
        if ex_vauipc = '1' then
            -- Para VAUIPC: replica PC em todas as lanes
            ex_valu_a <= ex_pc & ex_pc & ex_pc & ex_pc;
        else
            ex_valu_a <= ex_vs1_forwarded;
        end if;
    end process P_VALU_A_SELECT;
    
    -- Seleção do operando B da VALU
    P_VALU_B_SELECT : process(ex_valu_src, ex_imm, ex_vec_size, ex_vs2_forwarded)
    begin
        if ex_valu_src = '1' then
            -- Expande imediato conforme vec_size para todas as lanes
            ex_valu_b <= expand_imm_to_vector(ex_imm, ex_vec_size);
        else
            ex_valu_b <= ex_vs2_forwarded;
        end if;
    end process P_VALU_B_SELECT;
    
    -- ALU vetorial
    U_VALU : entity work.vector_alu
        port map (
            va_i        => ex_valu_a,
            vb_i        => ex_valu_b,
            valu_ctrl_i => ex_valu_ctrl,
            vec_size_i  => ex_vec_size,
            vresult_o   => ex_valu_result,
            vcarry_o    => ex_vcarry,
            voverflow_o => ex_voverflow
        );
    
    -- Comparador de Branch
    U_BRANCH_CMP : entity work.branch_comparator
        port map (
            a_i            => ex_rs1_forwarded,
            b_i            => ex_rs2_forwarded,
            funct3_i       => ex_funct3,
            branch_i       => ex_branch,
            branch_taken_o => ex_branch_taken,
            eq_o           => open,
            ne_o           => open
        );
    
    -- Cálculo do endereço de destino
    P_TARGET_ADDR : process(ex_pc, ex_imm, ex_jalr, ex_rs1_forwarded)
    begin
        if ex_jalr = '1' then
            ex_target_addr <= std_logic_vector(unsigned(ex_rs1_forwarded) + unsigned(ex_imm));
            ex_target_addr(0) <= '0';
        else
            ex_target_addr <= std_logic_vector(unsigned(ex_pc) + unsigned(ex_imm));
        end if;
    end process P_TARGET_ADDR;
    
    -- =========================================================================
    -- Hazard Unit
    -- =========================================================================
    
    U_HAZARD : entity work.hazard_unit
        port map (
            rs1_id_i       => id_rs1,
            rs2_id_i       => id_rs2,
            is_vector_id_i => id_ctrl_is_vector,
            rd_ex_i        => ex_rd_addr,
            mem_read_ex_i  => ex_mem_read,
            branch_taken_i => ex_branch_taken,
            jump_i         => ex_jump,
            stall_if_o     => stall_if,
            stall_id_o     => stall_id,
            flush_id_o     => flush_id,
            flush_ex_o     => flush_ex,
            hazard_type_o  => hazard_type
        );
    
    -- =========================================================================
    -- Registrador EX/MEM (escalar)
    -- =========================================================================
    
    U_EX_MEM : entity work.ex_mem_reg
        port map (
            clk_i         => clk_i,
            reset_i       => reset_i,
            flush_i       => '0',
            load_enable_i => load_enable_i,
            pc_plus4_i    => ex_pc_plus4,
            alu_result_i  => ex_alu_result,
            rs2_data_i    => ex_rs2_forwarded,
            rd_addr_i     => ex_rd_addr,
            zero_i        => ex_alu_zero,
            reg_write_i   => ex_reg_write,
            mem_to_reg_i  => ex_mem_to_reg,
            mem_write_i   => ex_mem_write,
            mem_read_i    => ex_mem_read,
            branch_i      => ex_branch,
            jump_i        => ex_jump,
            pc_plus4_o    => mem_pc_plus4,
            alu_result_o  => mem_alu_result,
            rs2_data_o    => mem_rs2_data,
            rd_addr_o     => mem_rd_addr,
            zero_o        => mem_zero,
            reg_write_o   => mem_reg_write,
            mem_to_reg_o  => mem_mem_to_reg,
            mem_write_o   => mem_mem_write,
            mem_read_o    => mem_mem_read,
            branch_o      => mem_branch,
            jump_o        => mem_jump
        );
    
    -- Registrador EX/MEM vetorial
    U_EX_MEM_V : entity work.ex_mem_vreg
        port map (
            clk_i          => clk_i,
            reset_i        => reset_i,
            flush_i        => '0',
            load_enable_i  => load_enable_i,
            valu_result_i  => ex_valu_result,
            vrd_addr_i     => ex_rd_addr,
            is_vector_i    => ex_is_vector,
            vreg_write_i   => ex_vreg_write,
            valu_result_o  => mem_valu_result,
            vrd_addr_o     => mem_vrd_addr,
            is_vector_o    => mem_is_vector,
            vreg_write_o   => mem_vreg_write
        );
    
    -- =========================================================================
    -- Estágio MEM: Memory Access
    -- =========================================================================
    
    dmem_addr_o  <= mem_alu_result;
    dmem_wdata_o <= mem_rs2_data;
    dmem_we_o    <= mem_mem_write and (not load_enable_i);
    mem_read_data <= dmem_rdata_i;
    
    -- =========================================================================
    -- Registrador MEM/WB (escalar)
    -- =========================================================================
    
    U_MEM_WB : entity work.mem_wb_reg
        port map (
            clk_i         => clk_i,
            reset_i       => reset_i,
            load_enable_i => load_enable_i,
            pc_plus4_i    => mem_pc_plus4,
            alu_result_i  => mem_alu_result,
            mem_data_i    => mem_read_data,
            rd_addr_i     => mem_rd_addr,
            reg_write_i   => mem_reg_write,
            mem_to_reg_i  => mem_mem_to_reg,
            jump_i        => mem_jump,
            pc_plus4_o    => wb_pc_plus4,
            alu_result_o  => wb_alu_result,
            mem_data_o    => wb_mem_data,
            rd_addr_o     => wb_rd_addr,
            reg_write_o   => wb_reg_write,
            mem_to_reg_o  => wb_mem_to_reg,
            jump_o        => wb_jump
        );
    
    -- Registrador MEM/WB vetorial
    U_MEM_WB_V : entity work.mem_wb_vreg
        port map (
            clk_i          => clk_i,
            reset_i        => reset_i,
            load_enable_i  => load_enable_i,
            valu_result_i  => mem_valu_result,
            vrd_addr_i     => mem_vrd_addr,
            vreg_write_i   => mem_vreg_write,
            valu_result_o  => wb_valu_result,
            vrd_addr_o     => wb_vrd_addr,
            vreg_write_o   => wb_vreg_write
        );
    
    -- =========================================================================
    -- Estágio WB: Write Back
    -- =========================================================================
    
    P_WB_DATA_SELECT : process(wb_jump, wb_mem_to_reg, wb_pc_plus4, wb_mem_data, wb_alu_result)
    begin
        if wb_jump = '1' then
            wb_write_data <= wb_pc_plus4;
        elsif wb_mem_to_reg = '1' then
            wb_write_data <= wb_mem_data;
        else
            wb_write_data <= wb_alu_result;
        end if;
    end process P_WB_DATA_SELECT;
    
    -- =========================================================================
    -- Saídas de Debug
    -- =========================================================================
    
    pc_debug_o           <= if_pc;
    instr_debug_o        <= id_instruction;
    alu_result_debug_o   <= ex_alu_result;
    stage_if_pc_o        <= if_pc;
    stage_id_pc_o        <= id_pc;
    stage_ex_pc_o        <= ex_pc;
    hazard_stall_o        <= stall_if or stall_id;
    hazard_flush_o        <= flush_id or flush_ex;
    
    -- Debug vetorial: split 128 bits em 4x32 bits para compatibilidade com Digital
    vreg_debug_lane0_o    <= vreg_debug_internal(31 downto 0);
    vreg_debug_lane1_o    <= vreg_debug_internal(63 downto 32);
    vreg_debug_lane2_o    <= vreg_debug_internal(95 downto 64);
    vreg_debug_lane3_o    <= vreg_debug_internal(127 downto 96);
    valu_result_lane0_o   <= ex_valu_result(31 downto 0);
    valu_result_lane1_o   <= ex_valu_result(63 downto 32);
    valu_result_lane2_o   <= ex_valu_result(95 downto 64);
    valu_result_lane3_o   <= ex_valu_result(127 downto 96);
    alu_carry_debug_o     <= ex_alu_carry;
    alu_overflow_debug_o  <= ex_alu_overflow;
    valu_carry_debug_o    <= ex_vcarry;
    valu_overflow_debug_o <= ex_voverflow;

end architecture rtl;
