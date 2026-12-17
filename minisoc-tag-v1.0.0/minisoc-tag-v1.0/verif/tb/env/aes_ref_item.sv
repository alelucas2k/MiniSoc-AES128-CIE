class aes_ref_item extends uvm_sequence_item;

    // Configuracao (valores dos registradores no momento do START)
    bit [127:0] key;
    bit [127:0] iv;
    bit [63:0]  counter;
    bit [8:0]   num_blocks;
    bit [2:0]   mode;
    bit         decrypt;

    // Dados
    bit [127:0] blocks_in[];    // blocos  da memoria no START
    bit [127:0] blocks_exp[];   // esperado segundo o refmod

    `uvm_object_utils_begin(aes_ref_item)
        `uvm_field_int(key,        UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(iv,         UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(counter,    UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(num_blocks, UVM_ALL_ON | UVM_DEC)
        `uvm_field_int(mode,       UVM_ALL_ON | UVM_DEC)
        `uvm_field_int(decrypt,    UVM_ALL_ON | UVM_BIN)
        `uvm_field_array_int(blocks_in,  UVM_ALL_ON | UVM_HEX)
        `uvm_field_array_int(blocks_exp, UVM_ALL_ON | UVM_HEX)
    `uvm_object_utils_end

    function new(string name = "aes_ref_item");
        super.new(name);
    endfunction

endclass : aes_ref_item