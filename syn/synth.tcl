
# ==========================================
# Semana 08 - Sintese Logica MiniSoC AES
# Synopsys Design Compiler
# Tecnologia SAED32
# ==========================================

set TOP minisoc_top

# Biblioteca tecnologica
set LIB "/Tools/PDK/SAED32/EDK_Digital/references/chiptop/clock_gating/dc/models/saed32rvt_tt1p05v25c.db"

if {![file exists $LIB]} {
    error "Biblioteca tecnologica nao encontrada"
}

set_app_var target_library [list $LIB]
set_app_var link_library [list "*" $LIB]

# Diretorios
file mkdir syn/work
file mkdir syn/reports
file mkdir syn/outputs

define_design_lib WORK -path syn/work

# ==========================================
# Leitura dos arquivos RTL
# ==========================================

set RTL_FILES [concat \
    [glob rtl/minisoc_aes/*.sv] \
    [glob rtl/minisoc_spi/*.sv] \
    [glob rtl/minisoc_pll/*.sv] \
    [glob rtl/minisoc_mem/*.sv] \
    [list rtl/minisoc_top.sv]]

if {![analyze -format sverilog $RTL_FILES]} {
    puts "ERRO: Falha na analise RTL"
    exit 1
}

if {![elaborate $TOP]} {
    puts "ERRO: Falha na elaboracao"
    exit 1
}

current_design $TOP

if {![link]} {
    puts "ERRO: Referencias nao resolvidas"
    exit 1
}
# ==========================================
# Verificacao inicial
# ==========================================

redirect syn/reports/check_design_pre.rpt {
    check_design
}

# ==========================================
# Restricoes de timing
# ==========================================

source syn/constraints.sdc

redirect syn/reports/check_timing_pre.rpt {
    check_timing
}

# ==========================================
# Sintese logica
# ==========================================

compile -map_effort medium

# ==========================================
# Relatorios
# ==========================================

redirect syn/reports/check_design.rpt {
    check_design
}

redirect syn/reports/check_timing.rpt {
    check_timing
}

redirect syn/reports/area.rpt {
    report_area -hierarchy
}

redirect syn/reports/timing.rpt {
    report_timing -delay_type max -max_paths 10
}

redirect syn/reports/timing_min.rpt {
    report_timing -delay_type min -max_paths 10
}

redirect syn/reports/power.rpt {
    report_power -hierarchy
}

redirect syn/reports/qor.rpt {
    report_qor
}

redirect syn/reports/clocks.rpt {
    report_clock
}

redirect syn/reports/constraints.rpt {
    report_constraint -all_violators
}

redirect syn/reports/references.rpt {
    report_reference -hierarchy
}

# ==========================================
# Geracao dos arquivos de saida
# ==========================================

change_names -rules verilog -hierarchy

write -format verilog -hierarchy \
    -output syn/outputs/minisoc_top_netlist.v

write -format ddc -hierarchy \
    -output syn/outputs/minisoc_top.ddc

write_sdc syn/outputs/minisoc_top.sdc

puts "FIM DO SCRIPT DE SINTESE W08"

exit

