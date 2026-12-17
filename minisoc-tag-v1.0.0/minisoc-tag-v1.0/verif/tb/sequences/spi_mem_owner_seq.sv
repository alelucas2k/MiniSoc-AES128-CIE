class spi_mem_owner_seq extends spi_base_seq;
    `uvm_object_utils(spi_mem_owner_seq)

    rand bit aes_owner;

    function new(string name = "spi_mem_owner_seq");
        super.new(name);
    endfunction

    virtual task body();
        bit [31:0] sys_ctrl;

        // 1. le o valor atual (PLL ligado/desligado e divisor)
        read_reg(REG_SYSTEM_CONTROL, sys_ctrl);

        // 2. troca so o bit 0 (MEM_SEL_AES)
        sys_ctrl[0] = aes_owner;
        `uvm_info("MEM_OWNER_SEQ", $sformatf(
            "Dono da memoria -> %s (SYSTEM_CONTROL = 0x%08h)",
            aes_owner ? "AES" : "interface externa", sys_ctrl), UVM_LOW)

        // 3. escreve e confere
        write_reg(REG_SYSTEM_CONTROL, sys_ctrl);
        check_reg(REG_SYSTEM_CONTROL, sys_ctrl);
    endtask

endclass : spi_mem_owner_seq