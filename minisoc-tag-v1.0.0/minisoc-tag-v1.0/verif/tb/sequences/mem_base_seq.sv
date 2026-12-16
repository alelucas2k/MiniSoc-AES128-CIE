// ----------------------------------------------------------------------------
// Sequence base da MEMORY DATA: acesso por palavra e por bloco AES.
//
// CAMINHO DE DADOS de uma chamada write_word/read_word:
//   tarefa cria 1 mem_seq_item -> sequencer -> mem_driver -> pinos da mem_if
//   - write: o driver apresenta addr/wdata/wr_en por 1 ciclo de mem_clk.
//   - read : o driver espera a latencia de 1 ciclo e devolve o dado em
//            item.rdata, no mesmo objeto.
//
// Bloco AES: 4 palavras seguidas. O bloco b ocupa as palavras 4b..4b+3,
// e a palavra 4b guarda os bits [127:96] (Block Guide, secao 7.1).
// So funciona com MEM_SEL_AES = 0 (interface externa dona da memoria).
// ----------------------------------------------------------------------------
class mem_base_seq extends uvm_sequence #(mem_seq_item);
    `uvm_object_utils(mem_base_seq)

    localparam int WORDS_PER_BLOCK = 4;
    localparam int MAX_BLOCKS      = 256;   // 1024 palavras / 4

    function new(string name = "mem_base_seq");
        super.new(name);
    endfunction

    // Escreve uma palavra (1 acesso)
    virtual task write_word(bit [9:0] word_addr, bit [31:0] word_data);
        mem_seq_item item;
        item = mem_seq_item::type_id::create("item_wr");
        start_item(item);
        if (!item.randomize() with {
            wr_en == 1'b1;
            addr  == word_addr;
            wdata == word_data;
        }) `uvm_fatal("MEM_BASE_SEQ", "Falha na randomizacao do write")
        finish_item(item);
    endtask

    // Le uma palavra (1 acesso) e devolve o valor em word_data
    virtual task read_word(bit [9:0] word_addr, output bit [31:0] word_data);
        mem_seq_item item;
        item = mem_seq_item::type_id::create("item_rd");
        start_item(item);
        if (!item.randomize() with {
            wr_en == 1'b0;
            addr  == word_addr;
        }) `uvm_fatal("MEM_BASE_SEQ", "Falha na randomizacao do read")
        finish_item(item);
        // o driver preencheu item.rdata durante o finish_item
        word_data = item.rdata;
    endtask

    // Checagem local de readback: le a palavra e compara com o esperado
    virtual task check_word(bit [9:0] word_addr, bit [31:0] expected);
        bit [31:0] read_value;
        read_word(word_addr, read_value);
        if (read_value !== expected)
            `uvm_error("MEM_CHECK", $sformatf(
                "Readback errado em mem[0x%03h]: esperado 0x%08h, lido 0x%08h",
                word_addr, expected, read_value))
        else
            `uvm_info("MEM_CHECK", $sformatf(
                "Readback OK em mem[0x%03h]: 0x%08h", word_addr, read_value), UVM_LOW)
    endtask

    // Escreve um bloco de 128 bits nas 4 palavras do bloco block_idx
    virtual task write_block(int unsigned block_idx, bit [127:0] block_data);
        for (int w = 0; w < WORDS_PER_BLOCK; w++)
            write_word(10'(block_idx * WORDS_PER_BLOCK + w),
                       block_data[127 - 32*w -: 32]);
    endtask

    // Le as 4 palavras do bloco block_idx e monta os 128 bits
    virtual task read_block(int unsigned block_idx, output bit [127:0] block_data);
        bit [31:0] word;
        for (int w = 0; w < WORDS_PER_BLOCK; w++) begin
            read_word(10'(block_idx * WORDS_PER_BLOCK + w), word);
            block_data[127 - 32*w -: 32] = word;
        end
    endtask

endclass : mem_base_seq