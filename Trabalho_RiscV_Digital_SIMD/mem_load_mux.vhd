-- =============================================================================
-- Multiplexador de Carga Assincrona de Memoria (Issue #1)
-- Quando load_enable_i = '0': a RAM recebe endereco, dado, WE e clock da CPU.
-- Quando load_enable_i = '1': a CPU congela e a RAM recebe os sinais externos
-- para carga assincrona de dados.
-- =============================================================================

library ieee;
use ieee.std_logic_1164.all;

entity mem_load_mux is
    port (
        load_enable_i : in  std_logic;
        cpu_addr_i    : in  std_logic_vector(7 downto 0);
        cpu_wdata_i   : in  std_logic_vector(31 downto 0);
        cpu_we_i      : in  std_logic;
        cpu_clk_i     : in  std_logic;
        ext_addr_i    : in  std_logic_vector(7 downto 0);
        ext_wdata_i   : in  std_logic_vector(31 downto 0);
        ext_we_i      : in  std_logic;
        ext_clk_i     : in  std_logic;
        ram_addr_o    : out std_logic_vector(7 downto 0);
        ram_wdata_o   : out std_logic_vector(31 downto 0);
        ram_we_o      : out std_logic;
        ram_clk_o     : out std_logic
    );
end entity mem_load_mux;

architecture rtl of mem_load_mux is
begin
    ram_addr_o  <= ext_addr_i  when load_enable_i = '1' else cpu_addr_i;
    ram_wdata_o <= ext_wdata_i when load_enable_i = '1' else cpu_wdata_i;
    ram_we_o    <= ext_we_i    when load_enable_i = '1' else cpu_we_i;
    ram_clk_o   <= ext_clk_i   when load_enable_i = '1' else cpu_clk_i;
end architecture rtl;
