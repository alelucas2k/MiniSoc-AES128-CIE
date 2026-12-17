import minisoc_env_pkg::*;

class aes_base_test extends uvm_test;
    `uvm_component_utils(aes_base_test)

    minisoc_environment env;
    rst_cfg             r_cfg;
    clk_cfg             c_cfg;
    spi_cfg             s_cfg;
    mem_cfg             m_cfg;

    int unsigned n_ops;   // operacoes AES executadas

    function new(string name = "aes_base_test", uvm_component parent = null);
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
        env.use_spi = 1'b1;   // SPI + memoria ligados -> o env cria o aes_refmod
        env.use_mem = 1'b1;
    endfunction

    // Nome do modo para o log
    function string mode_name(bit [2:0] m);
        case (m)
            3'b000:  return "ECB";
            3'b001:  return "CBC";
            3'b010:  return "PCBC";
            3'b011:  return "CFB";
            3'b100:  return "OFB";
            3'b101:  return "CTR";
            default: return "INVALIDO";
        endcase
    endfunction

    // Reset + PLL travado no divisor pedido (padrao /1)
    virtual task init_dut(bit [1:0] pll_div = 2'b00);
        rst_init_seq    rst_seq;
        spi_pll_cfg_seq pll_seq;

        rst_seq = rst_init_seq::type_id::create("rst_seq");
        rst_seq.start(env.r_agt.sqr);

        pll_seq = spi_pll_cfg_seq::type_id::create("pll_seq");
        if (!pll_seq.randomize() with { div_sel == pll_div; })
            `uvm_fatal("TEST", "Falha na randomizacao da spi_pll_cfg_seq")
        pll_seq.start(env.s_agt.sqr);
    endtask

    // Troca o dono da memoria: 1 = AES, 0 = interface externa
    virtual task set_mem_owner(bit to_aes);
        spi_mem_owner_seq owner_seq;
        owner_seq = spi_mem_owner_seq::type_id::create("owner_seq");
        if (!owner_seq.randomize() with { aes_owner == to_aes; })
            `uvm_fatal("TEST", "Falha na randomizacao da spi_mem_owner_seq")
        owner_seq.start(env.s_agt.sqr);
    endtask


    virtual task run_aes_op(
        input  bit [127:0] op_key,
        input  bit [127:0] op_iv,
        input  bit [63:0]  op_counter,
        input  bit [2:0]   op_mode,
        input  bit         op_decrypt,
        input  bit [127:0] data_in[],
        input  bit         load_data,
        output bit [127:0] data_out[]
    );
        mem_load_blocks_seq load_seq;
        mem_read_blocks_seq read_seq;
        spi_aes_cfg_seq     cfg_seq;
        spi_aes_start_seq   start_seq;
        aes_ref_item        exp;          // operacao publicada pelo aes_refmod
        int unsigned        n;
        int unsigned        n_err = 0;

        n = data_in.size();
        n_ops++;
        `uvm_info("AES_OP", $sformatf("=== Operacao %0d: %s %s, %0d bloco(s) ===",
            n_ops, mode_name(op_mode), op_decrypt ? "DECIFRA" : "CIFRA", n), UVM_LOW)

        // 1. Carga dos blocos (a interface externa e a dona da memoria)
        if (load_data) begin
            load_seq = mem_load_blocks_seq::type_id::create("load_seq");
            if (!load_seq.randomize() with { first_block == 0; num_blocks == n; })
                `uvm_fatal("TEST", "Falha na randomizacao da mem_load_blocks_seq")
            load_seq.blocks = data_in;   // troca os dados sorteados pelos do teste
            load_seq.start(env.m_agt.sqr);
        end

        // 2. Configuracao do AES (START = 0), com readback dos registradores
        cfg_seq = spi_aes_cfg_seq::type_id::create("cfg_seq");
        if (!cfg_seq.randomize() with {
            key        == op_key;
            iv         == op_iv;
            counter    == op_counter;
            mode       == op_mode;
            decrypt    == op_decrypt;
            num_blocks == n;
        }) `uvm_fatal("TEST", "Falha na randomizacao da spi_aes_cfg_seq")
        cfg_seq.start(env.s_agt.sqr);

        // 3. Memoria para o AES, START e espera do DONE
        //    (no START o refmod calcula o esperado e publica no exp_fifo)
        set_mem_owner(1'b1);
        start_seq = spi_aes_start_seq::type_id::create("start_seq");
        start_seq.mode       = op_mode;
        start_seq.decrypt    = op_decrypt;
        start_seq.num_blocks = n;
        start_seq.start(env.s_agt.sqr);

        // 4. Memoria de volta para a interface externa e leitura do resultado
        set_mem_owner(1'b0);
        read_seq = mem_read_blocks_seq::type_id::create("read_seq");
        read_seq.first_block = 0;
        read_seq.num_blocks  = n;
        read_seq.start(env.m_agt.sqr);
        data_out = read_seq.blocks;

        // 5. Esperado do aes_refmod (ap_expected -> exp_fifo)
        if (!env.exp_fifo.try_get(exp))
            `uvm_fatal("AES_CHECK", "O aes_refmod nao publicou esperado para esta operacao")

        // 5a. O refmod viu a mesma entrada que o teste carregou? (confere o
        //     caminho monitor -> TLM -> refmod e a memoria sombra)
        if (exp.blocks_in.size() != n)
            `uvm_error("AES_CHECK", $sformatf(
                "Refmod viu %0d bloco(s), o teste usou %0d", exp.blocks_in.size(), n))
        foreach (data_in[b])
            if (b < exp.blocks_in.size() && exp.blocks_in[b] !== data_in[b])
                `uvm_error("AES_CHECK", $sformatf(
                    "Entrada do refmod difere no bloco %0d: teste 0x%032h, refmod 0x%032h",
                    b, data_in[b], exp.blocks_in[b]))

        // 5b. Saida do DUT contra o esperado do refmod
        foreach (data_out[b]) begin
            if (b >= exp.blocks_exp.size() || data_out[b] !== exp.blocks_exp[b]) begin
                n_err++;
                `uvm_error("AES_CHECK", $sformatf(
                    "%s %s bloco %0d: esperado 0x%032h, DUT 0x%032h",
                    mode_name(op_mode), op_decrypt ? "decifra" : "cifra",
                    b, exp.blocks_exp[b], data_out[b]))
            end
        end
        if (n_err == 0)
            `uvm_info("AES_CHECK", $sformatf("%s %s: %0d bloco(s) iguais ao refmod",
                mode_name(op_mode), op_decrypt ? "decifra" : "cifra", n), UVM_LOW)
    endtask

    // Veredito unico no fim do log
    virtual function void report_phase(uvm_phase phase);
        uvm_report_server svr = uvm_report_server::get_server();
        super.report_phase(phase);
        if (svr.get_severity_count(UVM_ERROR) == 0 &&
            svr.get_severity_count(UVM_FATAL) == 0)
            `uvm_info("TEST_PASS", $sformatf("SUCESSO! %0d operacao(oes) AES iguais ao refmod", n_ops), UVM_NONE)
        else
            `uvm_info("TEST_FAIL", "FALHOU: veja os UVM_ERROR acima", UVM_NONE)
    endfunction

endclass : aes_base_test