RTL_DIR = ../../frontend/rtl

MINISOC_RTL = \
	$(RTL_DIR)/minisoc_aes/minisoc_aes_key_exp.sv \
	$(RTL_DIR)/minisoc_aes/minisoc_aes_dp.sv      \
	$(RTL_DIR)/minisoc_aes/minisoc_aes_top.sv     \
	$(RTL_DIR)/minisoc_mem/minisoc_memory.sv      \
	$(RTL_DIR)/minisoc_pll/minisoc_pll_mock.sv    \
	$(RTL_DIR)/minisoc_spi/minisoc_spi.sv         \
	$(RTL_DIR)/minisoc_top.sv

INCDIRS = \
	+incdir+./agents/rst_agent     \
	+incdir+./agents/clk_pll_agent \
	+incdir+./agents/spi_agent     \
	+incdir+./agents/mem_agent     \
	+incdir+./env 				\
	+incdir+./sequences            \
	+incdir+./tests

TB_FILES = \
	./agents/rst_agent/rst_if.sv                 \
	./agents/rst_agent/rst_agent_pkg.sv          \
	./agents/clk_pll_agent/clk_pll_if.sv         \
	./agents/clk_pll_agent/clk_pll_agent_pkg.sv  \
	./agents/spi_agent/spi_if.sv                 \
	./agents/spi_agent/spi_agent_pkg.sv          \
	./agents/mem_agent/mem_if.sv                 \
	./agents/mem_agent/mem_agent_pkg.sv          \
	./env/minisoc_env_pkg.sv 					\
	./top_tb.sv

# --- Modelo de referencia (C++ / DPI) ---
CRYPTOPP_HOME ?= $(HOME)/cryptopp_local

DPI_SRC  = ./refmod/cpp/aes_dpi_wrapper.cpp \
           ./refmod/cpp/aux_aes.cpp

DPI_OPTS = -CFLAGS "-std=c++11 -I$(CRYPTOPP_HOME)/include" \
           $(CRYPTOPP_HOME)/lib/libcryptopp.a

VCS_FLAGS = -full64 -sverilog -ntb_opts uvm-1.2 -kdb -debug_access+all \
            +ntb_random_seed=random -xlrm floating_pnt_constraint -timescale=1ps/1ps -l vcs_uvm.log

comp:
	vcs $(VCS_FLAGS) $(INCDIRS) $(MINISOC_RTL) $(TB_FILES) $(DPI_SRC) $(DPI_OPTS)

run:
	./simv +UVM_VERBOSITY=UVM_MEDIUM

# Smoke tests individuais (selecionados por +UVM_TESTNAME)
run_rst_smoke:
	./simv +UVM_VERBOSITY=UVM_MEDIUM +UVM_TESTNAME=rst_smoke_test

run_spi_smoke:
	./simv +UVM_VERBOSITY=UVM_MEDIUM +UVM_TESTNAME=spi_smoke_test

run_mem_smoke:
	./simv +UVM_VERBOSITY=UVM_MEDIUM +UVM_TESTNAME=mem_smoke_test

run_dut_cfg:
	./simv +UVM_VERBOSITY=UVM_MEDIUM +UVM_TESTNAME=dut_cfg_test +WAVE=dut_cfg -l dut_cfg_test.log

# T-MEM-BOUND: enderecos limite + blocos aleatorios com readback
run_mem_sanity:
	./simv +UVM_VERBOSITY=UVM_LOW +UVM_TESTNAME=mem_sanity_test +WAVE=mem_sanity -l mem_sanity_test.log

# T-MEM-OWN: escrita externa ignorada com MEM_SEL_AES = 1
run_mem_owner:
	./simv +UVM_VERBOSITY=UVM_LOW +UVM_TESTNAME=mem_owner_test +WAVE=mem_owner -l mem_owner_test.log

# T-AES-E2E: vetor FIPS-197 em ECB, cifra e decifra
run_aes_e2e:
	./simv +UVM_VERBOSITY=UVM_LOW +UVM_TESTNAME=aes_e2e_test +WAVE=aes_e2e -l aes_e2e_test.log

# T-AES-MODES: 6 modos x {1, 2, N} blocos x {cifra, decifra}
run_aes_modes:
	./simv +UVM_VERBOSITY=UVM_LOW +UVM_TESTNAME=aes_modes_test +WAVE=aes_modes -l aes_modes_test.log

# Mesmo teste com N ate 256 blocos (caso de N maximo)
run_aes_modes_max:
	./simv +UVM_VERBOSITY=UVM_LOW +UVM_TESTNAME=aes_modes_test +aes_max_blocks=256 +WAVE=aes_modes_max -l aes_modes_max.log







	
# Abre a simulação de forma interativa na GUI (Verdi ou DVE)
gui:
	./simv -gui -verdi_opts "-sswr signal.rc" &

# Abre o arquivo de ondas salvo diretamente no Verdi usando a base KDB compilada
verdi:
	verdi -dbdir ./simv.daidir -ssf minisoc_waves.fsdb -sswr signal.rc &

# Abre o arquivo de ondas VPD no DVE
dve:
	dve -vpd minisoc_waves.vpd &

clean:
	rm -rf csrc simv.daidir *.log
	rm -rf simv ucli.key *.vpd verdiLog *.fsdb novas.*
