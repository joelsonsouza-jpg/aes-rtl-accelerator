
# ==========================================
# Semana 08 - Timing Constraints
# MiniSoC AES
# ==========================================

# Clock de referencia: 2 GHz
create_clock -name REF_CLK \
    -period 0.500 [get_ports clk]

# Clock SPI: 25 MHz
create_clock -name SPI_CLK \
    -period 40.000 [get_ports spi_sclk]

# Clock da memoria: 200 MHz
create_clock -name MEM_CLK \
    -period 5.000 [get_ports mem_clk]

# Clock interno: divisor /8
# Cenario inicial: 250 MHz
create_generated_clock -name SYS_CLK \
    -source [get_ports clk] \
    -divide_by 8 \
    [get_pins u_pll/sys_clk_o]

# Incertezas iniciais de clock
set_clock_uncertainty 0.050 [get_clocks REF_CLK]
set_clock_uncertainty 0.100 [get_clocks SYS_CLK]
set_clock_uncertainty 0.200 [get_clocks SPI_CLK]
set_clock_uncertainty 0.100 [get_clocks MEM_CLK]

# Restricoes iniciais da interface SPI
set_input_delay -clock SPI_CLK -max 4.0 \
    [get_ports {spi_mosi spi_cs_n}]

set_input_delay -clock SPI_CLK -min 0.0 \
    [get_ports {spi_mosi spi_cs_n}]

set_output_delay -clock SPI_CLK -max 4.0 \
    [get_ports spi_miso]

set_output_delay -clock SPI_CLK -min 0.0 \
    [get_ports spi_miso]

# Restricoes iniciais da memoria
set_input_delay -clock MEM_CLK -max 0.5 \
    [get_ports {mem_i_data* mem_i_addr* mem_i_wr_en}]

set_input_delay -clock MEM_CLK -min 0.0 \
    [get_ports {mem_i_data* mem_i_addr* mem_i_wr_en}]

set_output_delay -clock MEM_CLK -max 0.5 \
    [get_ports mem_o_data*]

set_output_delay -clock MEM_CLK -min 0.0 \
    [get_ports mem_o_data*]

