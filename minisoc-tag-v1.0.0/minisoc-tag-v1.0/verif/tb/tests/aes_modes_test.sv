class aes_modes_test extends aes_base_test;
    `uvm_component_utils(aes_modes_test)

    int unsigned max_blocks = 16;

    rand bit [127:0]  key;
    rand bit [127:0]  iv;
    rand bit [63:0]   counter;
    rand bit [127:0]  plain[];
    rand bit [127:0]  cipher[];
    rand bit [127:0]  back[];
    int unsigned sizes[3];

    function new(string name = "aes_modes_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        // bit [127:0]  key;
        // bit [127:0]  iv;
        // bit [63:0]   counter;
        // bit [127:0]  plain[];
        // bit [127:0]  cipher[];
        // bit [127:0]  back[];
        // int unsigned sizes[3];
        phase.raise_objection(this);

        init_dut();   // reset + PLL travado em /1

        for (int m = 0; m < 6; m++) begin
            sizes = '{1, 2, $urandom_range(max_blocks, 3)};

            foreach (sizes[s]) begin
                // 1. configuracao e texto claro aleatorios
                this.raandomize();
                // key     = {$urandom, $urandom, $urandom, $urandom};
                // iv      = {$urandom, $urandom, $urandom, $urandom};
                // counter = {$urandom, $urandom};
                // plain   = new[sizes[s]];
                // foreach (plain[b])
                //     plain[b] = {$urandom, $urandom, $urandom, $urandom};

                // 2. cifra
                run_aes_op(key, iv, counter, m, 1'b0, plain, 1'b1, cipher);

                // 3. decifra o resultado, que ficou na memoria
                run_aes_op(key, iv, counter, m, 1'b1, cipher, 1'b0, back);

                // 4. ida e volta: tem que voltar ao texto claro
                foreach (plain[b]) begin
                    if (back[b] !== plain[b])
                        `uvm_error("AES_ROUNDTRIP", $sformatf(
                            "%s, %0d bloco(s): bloco %0d nao voltou ao original (0x%032h -> 0x%032h)",
                            mode_name(m), sizes[s], b, plain[b], back[b]))
                end
                `uvm_info("AES_ROUNDTRIP", $sformatf(
                    "%s, %0d bloco(s): cifra + decifra voltou ao texto claro",
                    mode_name(m), sizes[s]), UVM_LOW)
            end
        end

        #100ns;
        phase.drop_objection(this);
    endtask

endclass : aes_modes_test