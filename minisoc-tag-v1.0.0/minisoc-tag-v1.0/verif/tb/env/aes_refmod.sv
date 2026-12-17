// Funcao C em refmod/cpp/aes_dpi_wrapper.cpp (um bloco por chamada)
import "DPI-C" function void c_aes_process(
    input  bit [127:0] key,
    input  bit [127:0] iv,
    input  bit [127:0] block_in,
    output bit [127:0] block_out,
    input  int         mode,        // 0=ECB 1=CBC 2=PCBC 3=CFB 4=OFB 5=CTR
    input  int         is_decrypt   // 0=cifra 1=decifra
);

class aes_refmod extends uvm_component;
    `uvm_component_utils(aes_refmod)

    // --- portas TLM ---
    uvm_tlm_analysis_fifo #(spi_seq_item)          spi_fifo;     // entrada SPI
    uvm_analysis_imp      #(mem_seq_item, aes_refmod) mem_imp;   // entrada memoria
    uvm_analysis_port     #(aes_ref_item)          ap_expected;  // saida

    // --- enderecos dos registradores  ---
    localparam bit [5:0] REG_COUNTER_HI     = 6'h08;
    localparam bit [5:0] REG_COUNTER_LO     = 6'h09;
    localparam bit [5:0] REG_NUM_BLOCKS     = 6'h0A;
    localparam bit [5:0] REG_AES_CONTROL    = 6'h0B;
    localparam bit [5:0] REG_SYSTEM_CONTROL = 6'h0E;

    // --- codigos de modo (campo MODE do AES_CONTROL) ---
    localparam int MODE_ECB  = 0;
    localparam int MODE_CBC  = 1;
    localparam int MODE_PCBC = 2;
    localparam int MODE_CFB  = 3;
    localparam int MODE_OFB  = 4;
    localparam int MODE_CTR  = 5;

    // --- copias do DUT ---
    bit [31:0] regs [16];          // registradores 0x00..0x0F
    bit [31:0] mem_shadow [1024];  // memoria sombra, uma palavra por endereco
    bit        mem_written [1024]; // 1 = endereco ja escrito pelo TB

    int unsigned n_ops;            // operacoes publicadas

    function new(string name = "aes_refmod", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        spi_fifo    = new("spi_fifo", this);
        mem_imp     = new("mem_imp", this);
        ap_expected = new("ap_expected", this);
    endfunction

    // Entrada SPI: tira os frames da FIFO, um de cada vez, na ordem
    virtual task run_phase(uvm_phase phase);
        spi_seq_item item;
        forever begin
            spi_fifo.get(item);   
            handle_spi(item);
        end
    endtask

    // So escritas mudam o estado. Leituras (frame A) e o NOP (frame B) tem
    // rwb = 1 e sao ignorados.
    virtual function void handle_spi(spi_seq_item t);
        if (t.rwb) return;

        if (t.addr == REG_AES_CONTROL) begin
            regs[REG_AES_CONTROL] = {t.wdata[31:1], 1'b0};  // START le sempre 0
            if (t.wdata[0]) start_operation(t.wdata);
        end
        else if (t.addr <= REG_NUM_BLOCKS || t.addr == REG_SYSTEM_CONTROL) begin
            regs[t.addr[3:0]] = t.wdata;
        end
    endfunction

    // Entrada memoria: chamada pelo mem_monitor a cada acesso externo
    virtual function void write(mem_seq_item t);
        if (!t.wr_en) return;                        // leitura nao muda nada
        if (regs[REG_SYSTEM_CONTROL][0]) return;     // memoria com o AES: o DUT ignora
        mem_shadow[t.addr]  = t.wdata;
        mem_written[t.addr] = 1'b1;
    endfunction

    // START: monta a operacao, calcula o esperado e publica
    virtual function void start_operation(bit [31:0] ctrl);
        aes_ref_item op;
        int unsigned n;

        // Mesmas condicoes do DUT para aceitar o START
        if (!regs[REG_SYSTEM_CONTROL][0]) begin
            `uvm_warning("REFMOD", "START com MEM_SEL_AES = 0: o DUT ignora, nada a calcular")
            return;
        end
        if (!regs[REG_SYSTEM_CONTROL][1]) begin
            `uvm_warning("REFMOD", "START com PLL_ENABLE = 0: o DUT ignora, nada a calcular")
            return;
        end

        n = regs[REG_NUM_BLOCKS][8:0];
        if (n < 1 || n > 256 || ctrl[4:2] > MODE_CTR) begin
            `uvm_warning("REFMOD", $sformatf(
                "Configuracao fora da faixa (NUM_BLOCKS=%0d, MODE=%0d): sem esperado",
                n, ctrl[4:2]))
            return;
        end

        // 1. Configuracao vista no SPI
        op            = aes_ref_item::type_id::create("op");
        op.key        = {regs[0], regs[1], regs[2], regs[3]};   // KEY0 = bits 127:96
        op.iv         = {regs[4], regs[5], regs[6], regs[7]};   // IV0  = bits 127:96
        op.counter    = {regs[REG_COUNTER_HI], regs[REG_COUNTER_LO]};
        op.num_blocks = n;
        op.mode       = ctrl[4:2];
        op.decrypt    = ctrl[1];

        // 2. Blocos 0..N-1 da memoria sombra (palavra 4b = bits 127:96)
        op.blocks_in = new[n];
        foreach (op.blocks_in[b]) begin
            for (int w = 0; w < 4; w++) begin
                if (!mem_written[4*b + w])
                    `uvm_warning("REFMOD", $sformatf(
                        "Endereco 0x%03h nunca escrito pelo TB: esperado vai usar 0", 4*b + w))
                op.blocks_in[b][127 - 32*w -: 32] = mem_shadow[4*b + w];
            end
        end

        // 3. Calculo do esperado
        compute(op);

        // 4. O AES grava o resultado no mesmo lugar: atualiza a memoria sombra
        foreach (op.blocks_exp[b])
            for (int w = 0; w < 4; w++) begin
                mem_shadow[4*b + w]  = op.blocks_exp[b][127 - 32*w -: 32];
                mem_written[4*b + w] = 1'b1;
            end

        // 5. Publica
        n_ops++;
        `uvm_info("REFMOD", $sformatf(
            "Operacao %0d: modo %0d %s, %0d bloco(s). Esperado:",
            n_ops, op.mode, op.decrypt ? "DECIFRA" : "CIFRA", n), UVM_LOW)
        op.print();
        ap_expected.write(op);
    endfunction


    virtual function void compute(aes_ref_item op);
        bit [127:0] chain = op.iv;       // valor encadeado, comeca no IV
        bit [63:0]  ctr   = op.counter;  // contador do CTR
        bit [127:0] out;

        op.blocks_exp = new[op.blocks_in.size()];

        foreach (op.blocks_in[b]) begin
            case (op.mode)
                MODE_ECB: begin
                    c_aes_process(op.key, 128'h0, op.blocks_in[b], out, MODE_ECB, op.decrypt);
                end
                MODE_CBC: begin
                    c_aes_process(op.key, chain, op.blocks_in[b], out, MODE_CBC, op.decrypt);
                    chain = op.decrypt ? op.blocks_in[b] : out;   // chain = cifrado
                end
                MODE_PCBC: begin
                    c_aes_process(op.key, chain, op.blocks_in[b], out, MODE_PCBC, op.decrypt);
                    chain = op.blocks_in[b] ^ out;                // chain = p ^ c
                end
                MODE_CFB: begin
                    c_aes_process(op.key, chain, op.blocks_in[b], out, MODE_CFB, op.decrypt);
                    chain = op.decrypt ? op.blocks_in[b] : out;   // chain = cifrado
                end
                MODE_OFB: begin
                    c_aes_process(op.key, chain, op.blocks_in[b], out, MODE_OFB, op.decrypt);
                    chain = op.blocks_in[b] ^ out;                // chain = E(chain)
                end
                MODE_CTR: begin
                    c_aes_process(op.key, op.iv ^ {64'b0, ctr}, op.blocks_in[b], out, MODE_CTR, op.decrypt);
                    ctr = ctr + 1;
                end
            endcase
            op.blocks_exp[b] = out;
        end
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("REFMOD", $sformatf("%0d operacao(oes) AES calculada(s)", n_ops), UVM_LOW)
    endfunction

endclass : aes_refmod