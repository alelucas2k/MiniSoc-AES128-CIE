class aes_e2e_test extends aes_base_test;
    `uvm_component_utils(aes_e2e_test)

    localparam bit [127:0] FIPS_KEY    = 128'h000102030405060708090a0b0c0d0e0f;
    localparam bit [127:0] FIPS_PLAIN  = 128'h00112233445566778899aabbccddeeff;
    localparam bit [127:0] FIPS_CIPHER = 128'h69c4e0d86a7b0430d8cdb78070b4c55a;

    function new(string name = "aes_e2e_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        bit [127:0] plain[];
        bit [127:0] cipher[];
        bit [127:0] back[];
        phase.raise_objection(this);

        init_dut();   // reset + PLL travado em /1

        // 1. Cifra 1 bloco em ECB (IV e contador nao sao usados no ECB)
        plain = new[1];
        plain[0] = FIPS_PLAIN;
        run_aes_op(FIPS_KEY, 128'h0, 64'h0, 3'b000, 1'b0, plain, 1'b1, cipher);

        if (cipher[0] !== FIPS_CIPHER)
            `uvm_error("FIPS_CHECK", $sformatf(
                "Cifra difere do FIPS-197: esperado 0x%032h, DUT 0x%032h",
                FIPS_CIPHER, cipher[0]))
        else
            `uvm_info("FIPS_CHECK", $sformatf(
                "Cifra igual ao FIPS-197: 0x%032h", cipher[0]), UVM_LOW)

        // 2. Decifra o resultado, que ficou na memoria (load_data = 0)
        run_aes_op(FIPS_KEY, 128'h0, 64'h0, 3'b000, 1'b1, cipher, 1'b0, back);

        if (back[0] !== FIPS_PLAIN)
            `uvm_error("FIPS_CHECK", $sformatf(
                "Decifra nao voltou ao original: esperado 0x%032h, DUT 0x%032h",
                FIPS_PLAIN, back[0]))
        else
            `uvm_info("FIPS_CHECK", "Decifra voltou ao bloco original", UVM_LOW)

        #100ns;
        phase.drop_objection(this);
    endtask

endclass : aes_e2e_test