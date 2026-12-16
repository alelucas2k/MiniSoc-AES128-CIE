// ----------------------------------------------------------------------------
// Leitura de blocos AES da memoria pela interface externa.
//
// O teste preenche first_block e num_blocks antes do start. Ao final,
// blocks[] tem os 128 bits lidos de cada bloco, na mesma ordem.
// ----------------------------------------------------------------------------
class mem_read_blocks_seq extends mem_base_seq;
    `uvm_object_utils(mem_read_blocks_seq)

    int unsigned first_block;
    int unsigned num_blocks;
    bit [127:0]  blocks[];   // saida: preenchido pelo body

    function new(string name = "mem_read_blocks_seq");
        super.new(name);
    endfunction

    virtual task body();
        `uvm_info("MEM_READ_SEQ", $sformatf(
            "Lendo %0d bloco(s) a partir do bloco %0d", num_blocks, first_block), UVM_LOW)

        blocks = new[num_blocks];
        foreach (blocks[b])
            read_block(first_block + b, blocks[b]);
    endtask

endclass : mem_read_blocks_seq