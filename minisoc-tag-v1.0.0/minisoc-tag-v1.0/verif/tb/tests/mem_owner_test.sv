import minisoc_env_pkg::*;

// ----------------------------------------------------------------------------
// Teste de dono da memoria (T-MEM-OWN, ST-MEM-03).
//
// Fluxo:
//   1. reset (dono = interface externa)
//   2. liga o PLL em /1 (a memoria precisa de clock quando o AES for dono)
//   3. carrega blocos aleatorios pela interface externa
//   4. dono = AES (MEM_SEL_AES = 1)
//   5. tenta sobrescrever os mesmos blocos pela interface externa
//   6. dono = interface externa (MEM_SEL_AES = 0)
//   7. le os blocos: tem que ser o conteudo do passo 3, nao o do passo 5
// ----------------------------------------------------------------------------
class mem_owner_test extends uvm_test;
    `uvm_component_utils(mem_owner_test)

    minisoc_environment env;
    rst_cfg             r_cfg;
    clk_cfg             c_cfg;
    spi_cfg             s_cfg;
    mem_cfg             m_cfg;

    function new(string name = "mem_owner_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        r_cfg = rst_cfg::type_id::create("r_cfg");
        if (!uvm_config_db#(virtual rst_if)::get(this, "", "rst_vif", r_cfg.vif))
            `uvm_fatal("TEST", "Nao encontrou rst_vif no uvm_config_db")
        r_cfg.is_active = UVM_ACTIVE;
        uvm_config_db#(rst_cfg)::set(this, "env.r_agt", "cfg", r_cfg);

        c_cfg = clk_cfg::type_id::create("c_cfg");
        if (!uvm_config_db#(virtual clk_pll_if)::get(this, "", "clk_vif", c_cfg.vif))
            `uvm_fatal("TEST", "Nao encontrou clk_vif no uvm_config_db")
        c_cfg.is_active = UVM_ACTIVE;
        uvm_config_db#(clk_cfg)::set(this, "env.c_agt", "cfg", c_cfg);

        s_cfg = spi_cfg::type_id::create("s_cfg");
        if (!uvm_config_db#(virtual spi_if)::get(this, "", "spi_vif", s_cfg.vif))
            `uvm_fatal("TEST", "Nao encontrou spi_vif no uvm_config_db")
        s_cfg.is_active = UVM_ACTIVE;
        uvm_config_db#(spi_cfg)::set(this, "env.s_agt", "cfg", s_cfg);

        m_cfg = mem_cfg::type_id::create("m_cfg");
        if (!uvm_config_db#(virtual mem_if)::get(this, "", "mem_vif", m_cfg.vif))
            `uvm_fatal("TEST", "Nao encontrou mem_vif no uvm_config_db")
        m_cfg.is_active = UVM_ACTIVE;
        uvm_config_db#(mem_cfg)::set(this, "env.m_agt", "cfg", m_cfg);

        env = minisoc_environment::type_id::create("env", this);
        env.use_spi = 1'b1;
        env.use_mem = 1'b1;
    endfunction

    virtual task run_phase(uvm_phase phase);
        rst_init_seq        rst_seq;
        spi_pll_cfg_seq     pll_seq;
        spi_mem_owner_seq   owner_seq;
        mem_load_blocks_seq load_seq;      // conteudo original
        mem_load_blocks_seq intruder_seq;  // escrita que deve ser ignorada
        mem_read_blocks_seq read_seq;
        phase.raise_objection(this);

        // 1. Reset
        rst_seq = rst_init_seq::type_id::create("rst_seq");
        rst_seq.start(env.r_agt.sqr);

        // 2. PLL ligado em /1: a memoria tera clock quando o AES for o dono
        pll_seq = spi_pll_cfg_seq::type_id::create("pll_seq");
        if (!pll_seq.randomize() with { div_sel == 2'b00; })
            `uvm_fatal("TEST", "Falha na randomizacao da spi_pll_cfg_seq")
        pll_seq.start(env.s_agt.sqr);

        // 3. Conteudo original pela interface externa
        load_seq = mem_load_blocks_seq::type_id::create("load_seq");
        if (!load_seq.randomize() with { num_blocks inside {[1:2]}; })
            `uvm_fatal("TEST", "Falha na randomizacao da mem_load_blocks_seq")
        load_seq.start(env.m_agt.sqr);

        // 4. AES vira o dono da memoria
        owner_seq = spi_mem_owner_seq::type_id::create("owner_aes");
        if (!owner_seq.randomize() with { aes_owner == 1'b1; })
            `uvm_fatal("TEST", "Falha na randomizacao da spi_mem_owner_seq")
        owner_seq.start(env.s_agt.sqr);

        // 5. Tentativa de sobrescrever os mesmos blocos com outros dados
        intruder_seq = mem_load_blocks_seq::type_id::create("intruder_seq");
        if (!intruder_seq.randomize() with {
            first_block == load_seq.first_block;
            num_blocks  == load_seq.num_blocks;
        }) `uvm_fatal("TEST", "Falha na randomizacao da intruder_seq")
        intruder_seq.start(env.m_agt.sqr);

        // 6. Interface externa volta a ser a dona
        owner_seq = spi_mem_owner_seq::type_id::create("owner_ext");
        if (!owner_seq.randomize() with { aes_owner == 1'b0; })
            `uvm_fatal("TEST", "Falha na randomizacao da spi_mem_owner_seq")
        owner_seq.start(env.s_agt.sqr);

        // 7. Le e confere: tem que ser o conteudo ORIGINAL
        read_seq = mem_read_blocks_seq::type_id::create("read_seq");
        read_seq.first_block = load_seq.first_block;
        read_seq.num_blocks  = load_seq.num_blocks;
        read_seq.start(env.m_agt.sqr);

        foreach (load_seq.blocks[b]) begin
            if (read_seq.blocks[b] !== load_seq.blocks[b])
                `uvm_error("MEM_OWNER_CHECK", $sformatf(
                    "Bloco %0d alterado com MEM_SEL_AES = 1: esperado 0x%032h, lido 0x%032h",
                    load_seq.first_block + b, load_seq.blocks[b], read_seq.blocks[b]))
            else
                `uvm_info("MEM_OWNER_CHECK", $sformatf(
                    "Bloco %0d intacto: escrita externa ignorada com o AES como dono",
                    load_seq.first_block + b), UVM_LOW)
        end

        #100ns;
        phase.drop_objection(this);
    endtask

    virtual function void report_phase(uvm_phase phase);
        uvm_report_server svr = uvm_report_server::get_server();
        super.report_phase(phase);
        if (svr.get_severity_count(UVM_ERROR) == 0 &&
            svr.get_severity_count(UVM_FATAL) == 0)
            `uvm_info("TEST_PASS", "SUCESSO! Escrita externa ignorada com o AES como dono da memoria", UVM_NONE)
        else
            `uvm_info("TEST_FAIL", "FALHOU: veja os UVM_ERROR acima", UVM_NONE)
    endfunction

endclass : mem_owner_test