class spi_aes_start_seq extends spi_base_seq;
    `uvm_object_utils(spi_aes_start_seq)

    // Preenchidos pelo teste antes do start
    bit [2:0]    mode;
    bit          decrypt;
    int unsigned num_blocks;

    int max_polls = 1000;

    function new(string name = "spi_aes_start_seq");
        super.new(name);
    endfunction

    virtual task body();
        bit [31:0] status;
        bit        finished = 1'b0;
        int        polls    = 0;

        // 1. START, repetindo modo e direcao
        write_reg(REG_AES_CONTROL, {27'b0, mode, decrypt, 1'b1});

        // 2. espera DONE (bit 1) ou ERROR (bit 2)
        while (!finished && polls < max_polls) begin
            read_reg(REG_AES_STATUS, status);
            finished = status[1] | status[2];
            polls++;
        end

        // 3. checagens do status final
        if (!finished)
            `uvm_error("AES_START_SEQ", $sformatf(
                "AES nao terminou apos %0d leituras de AES_STATUS", max_polls))
        else if (status[2])
            `uvm_error("AES_START_SEQ", "AES terminou com ERROR = 1")
        else if (status[11:3] != num_blocks)
            `uvm_error("AES_START_SEQ", $sformatf(
                "BLOCKS_DONE = %0d, esperado %0d", status[11:3], num_blocks))
        else
            `uvm_info("AES_START_SEQ", $sformatf(
                "AES DONE: %0d bloco(s) processado(s), %0d leitura(s) de status",
                num_blocks, polls), UVM_LOW)
    endtask

endclass : spi_aes_start_seq