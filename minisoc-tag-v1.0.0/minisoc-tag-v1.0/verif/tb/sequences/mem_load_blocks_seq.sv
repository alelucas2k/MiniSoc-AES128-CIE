// ----------------------------------------------------------------------------
// Carga de blocos AES na memoria pela interface externa.
//
// Escreve num_blocks blocos de 128 bits a partir do bloco first_block.
// Os dados ficam em blocks[], para o teste usar como valor esperado depois
// (e, em dezembro, como entrada do modelo de referencia).
// ----------------------------------------------------------------------------
class mem_load_blocks_seq extends mem_base_seq;
    `uvm_object_utils(mem_load_blocks_seq)

    rand int unsigned first_block;   // primeiro bloco (0..255)
    rand int unsigned num_blocks;    // quantos blocos (1..256)
    rand bit [127:0]  blocks[];      // um elemento por bloco

    // Faixa valida: os blocos precisam caber nos 256 da memoria
    constraint c_range {
        num_blocks  inside {[1:MAX_BLOCKS]};
        first_block < MAX_BLOCKS;
        first_block + num_blocks <= MAX_BLOCKS;
        blocks.size() == num_blocks;
    }

    function new(string name = "mem_load_blocks_seq");
        super.new(name);
    endfunction

    virtual task body();
        `uvm_info("MEM_LOAD_SEQ", $sformatf(
            "Carregando %0d bloco(s) a partir do bloco %0d (palavra 0x%03h)",
            num_blocks, first_block, first_block * WORDS_PER_BLOCK), UVM_LOW)

        foreach (blocks[b])
            write_block(first_block + b, blocks[b]);
    endtask

endclass : mem_load_blocks_seq