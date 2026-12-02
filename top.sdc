create_clock -name MAX10_CLK1_50 -period 20.000 [get_ports {MAX10_CLK1_50}]
create_generated_clock -name cpu_clk -source [get_ports {MAX10_CLK1_50}] -divide_by 2 [get_registers {cpu_clk}]
derive_clock_uncertainty
