import minisoc_env_pkg::*;

// ----------------------------------------------------------------------------
// Teste de sanidade da MEMORY DATA (T-MEM-BOUND do vPlan).
//
// O que ele monta (pelo environment):
//   - rst_agent (ativo) e clk_agent (ativo): reset e referencia de 2 GHz.
//   - mem_agent (ativo): mestre externo da memoria a 200 MHz.
//
// O que ele verifica:
//   1. Enderecos limite 0, 3, 1020 e 1023 com padrao e complemento.
//   2. n_iter rodadas: carrega de 1 a 4 blocos aleatorios num ponto
//      aleatorio da memoria, le de volta e compara bloco a bloco.
//   3. O monitor de memoria publicou exatamente os acessos enviados.
// ----------------------------------------------------------------------------
class mem_sanity_test extends uvm_test;
    `uvm_component_utils(mem_sanity_test)

    minisoc_environment env;
    rst_cfg             r_cfg;
    clk_cfg             c_cfg;
    mem_cfg             m_cfg;

    int unsigned n_iter = 3;          // rodadas de blocos aleatorios
    int unsigned expected_accesses;   // acessos que o monitor deve ver

    function new(string name = "mem_sanity_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        // Reset -> env.r_agt
        r_cfg = rst_cfg::type_id::create("r_cfg");
        if (!uvm_config_db#(virtual rst_if)::get(this, "", "rst_vif", r_cfg.vif))
            `uvm_fatal("TEST", "Nao encontrou rst_vif no uvm_config_db")
        r_cfg.is_active = UVM_ACTIVE;
        uvm_config_db#(rst_cfg)::set(this, "env.r_agt", "cfg", r_cfg);

        // Clock -> env.c_agt
        c_cfg = clk_cfg::type_id::create("c_cfg");
        if (!uvm_config_db#(virtual clk_pll_if)::get(this, "", "clk_vif", c_cfg.vif))
            `uvm_fatal("TEST", "Nao encontrou clk_vif no uvm_config_db")
        c_cfg.is_active = UVM_ACTIVE;
        uvm_config_db#(clk_cfg)::set(this, "env.c_agt", "cfg", c_cfg);

        // Memoria -> env.m_agt
        m_cfg = mem_cfg::type_id::create("m_cfg");
        if (!uvm_config_db#(virtual mem_if)::get(this, "", "mem_vif", m_cfg.vif))
            `uvm_fatal("TEST", "Nao encontrou mem_vif no uvm_config_db")
        m_cfg.is_active = UVM_ACTIVE;
        uvm_config_db#(mem_cfg)::set(this, "env.m_agt", "cfg", m_cfg);

        env = minisoc_environment::type_id::create("env", this);
        env.use_mem = 1'b1;
    endfunction

    virtual task run_phase(uvm_phase phase);
        rst_init_seq        rst_seq;
        mem_bound_seq       bound_seq;
        mem_load_blocks_seq load_seq;
        mem_read_blocks_seq read_seq;
        phase.raise_objection(this);

        // 1. Reset inicial (garante MEM_SEL_AES = 0: interface externa e a dona)
        rst_seq = rst_init_seq::type_id::create("rst_seq");
        rst_seq.start(env.r_agt.sqr);

        // 2. Enderecos limite: 16 acessos
        bound_seq = mem_bound_seq::type_id::create("bound_seq");
        bound_seq.start(env.m_agt.sqr);
        expected_accesses = 16;

        // 3. Blocos aleatorios: carrega, le de volta e compara
        for (int it = 0; it < n_iter; it++) begin
            load_seq = mem_load_blocks_seq::type_id::create($sformatf("load_seq_%0d", it));
            if (!load_seq.randomize() with { num_blocks inside {[1:4]}; })
                `uvm_fatal("TEST", "Falha na randomizacao da mem_load_blocks_seq")
            load_seq.start(env.m_agt.sqr);

            read_seq = mem_read_blocks_seq::type_id::create($sformatf("read_seq_%0d", it));
            read_seq.first_block = load_seq.first_block;
            read_seq.num_blocks  = load_seq.num_blocks;
            read_seq.start(env.m_agt.sqr);

            foreach (load_seq.blocks[b]) begin
                if (read_seq.blocks[b] !== load_seq.blocks[b])
                    `uvm_error("MEM_BLOCK_CHECK", $sformatf(
                        "Bloco %0d errado: esperado 0x%032h, lido 0x%032h",
                        load_seq.first_block + b, load_seq.blocks[b], read_seq.blocks[b]))
                else
                    `uvm_info("MEM_BLOCK_CHECK", $sformatf(
                        "Bloco %0d OK: 0x%032h", load_seq.first_block + b, read_seq.blocks[b]), UVM_LOW)
            end

            // cada bloco = 4 escritas + 4 leituras
            expected_accesses += load_seq.num_blocks * 4 * 2;
        end

        #100ns; // folga para o monitor publicar o ultimo acesso

        // 4. O monitor tem que ter visto exatamente os acessos enviados
        if (env.m_list.count != expected_accesses)
            `uvm_error("TEST_FAIL", $sformatf(
                "Monitor de memoria publicou %0d acessos, esperado %0d",
                env.m_list.count, expected_accesses))

        phase.drop_objection(this);
    endtask

    // Veredito unico no fim do log
    virtual function void report_phase(uvm_phase phase);
        uvm_report_server svr = uvm_report_server::get_server();
        super.report_phase(phase);
        if (svr.get_severity_count(UVM_ERROR) == 0 &&
            svr.get_severity_count(UVM_FATAL) == 0)
            `uvm_info("TEST_PASS", "SUCESSO! Memoria lida e escrita corretamente nos limites e em blocos aleatorios", UVM_NONE)
        else
            `uvm_info("TEST_FAIL", "FALHOU: veja os UVM_ERROR acima", UVM_NONE)
    endfunction

endclass : mem_sanity_test