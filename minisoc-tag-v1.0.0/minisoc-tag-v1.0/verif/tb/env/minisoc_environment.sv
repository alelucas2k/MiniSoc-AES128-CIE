class minisoc_environment extends uvm_env;
    `uvm_component_utils(minisoc_environment)

    // --- chaves de habilitacao ---
    bit use_rst = 1'b1;
    bit use_clk = 1'b1;
    bit use_spi = 1'b0;
    bit use_mem = 1'b0;

    // --- agents ---
    rst_agent     r_agt;
    clk_pll_agent c_agt;
    spi_agent     s_agt;
    mem_agent     m_agt;

    // --- listeners (camada de analise) ---
    rst_listener  r_list;
    clk_listener  c_list;
    spi_listener  s_list;
    mem_listener  m_list;

    // --- modelo de referencia (criado quando SPI e memoria estao ligados) ---
    aes_refmod                           aes_rm;
    uvm_tlm_analysis_fifo #(aes_ref_item) exp_fifo;  

    function new(string name = "minisoc_environment", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (use_rst) begin
            r_agt  = rst_agent::type_id::create("r_agt", this);
            r_list = rst_listener::type_id::create("r_list", this);
        end

        if (use_clk) begin
            c_agt  = clk_pll_agent::type_id::create("c_agt", this);
            c_list = clk_listener::type_id::create("c_list", this);
        end

        if (use_spi) begin
            s_agt  = spi_agent::type_id::create("s_agt", this);
            s_list = spi_listener::type_id::create("s_list", this);
        end

        if (use_mem) begin
            m_agt  = mem_agent::type_id::create("m_agt", this);
            m_list = mem_listener::type_id::create("m_list", this);
        end

        // O refmod precisa das duas entradas: configuracao (SPI) e dados (memoria)
        if (use_spi && use_mem) begin
            aes_rm   = aes_refmod::type_id::create("aes_rm", this);
            exp_fifo = new("exp_fifo", this);
        end
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        // Cada monitor publica no seu listener. 
        if (use_rst) r_agt.ap.connect(r_list.analysis_export);
        if (use_clk) c_agt.ap.connect(c_list.analysis_export);
        if (use_spi) s_agt.ap.connect(s_list.analysis_export);
        if (use_mem) m_agt.ap.connect(m_list.analysis_export);

        // refmod
        if (use_spi && use_mem) begin
            s_agt.ap.connect(aes_rm.spi_fifo.analysis_export);
            m_agt.ap.connect(aes_rm.mem_imp);
            aes_rm.ap_expected.connect(exp_fifo.analysis_export);
        end
    endfunction

    virtual function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        uvm_top.print_topology();
    endfunction

endclass : minisoc_environment
