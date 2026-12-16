// ----------------------------------------------------------------------------
// Endereco limite da memoria (ST-MEM-02).
//
// Para cada passe:
//   1. escreve um padrao diferente em cada endereco limite;
//   2. le todos de volta e compara.
// Escrever TODOS antes de ler pega erro de endereco: se uma escrita cair
// no lugar errado, ela sobrescreve outro limite e a releitura dele falha.
//
// Padrao do passe 0: {16'hA5A5, 6'b0, endereco}  -> unico por endereco
// Padrao do passe 1: complemento do passe 0       -> cada bit em 0 e em 1
// ----------------------------------------------------------------------------
class mem_bound_seq extends mem_base_seq;
    `uvm_object_utils(mem_bound_seq)

    // Inicio e fim do bloco 0 e do bloco 255
    bit [9:0] bound_addrs [4] = '{10'd0, 10'd3, 10'd1020, 10'd1023};

    function new(string name = "mem_bound_seq");
        super.new(name);
    endfunction

    // Padrao de teste para um endereco em um dado passe
    function bit [31:0] make_pattern(bit [9:0] word_addr, int pass);
        bit [31:0] pattern;
        pattern = {16'hA5A5, 6'b0, word_addr};
        if (pass == 1)
            pattern = ~pattern;
        return pattern;
    endfunction

    virtual task body();
        for (int pass = 0; pass < 2; pass++) begin
            `uvm_info("MEM_BOUND_SEQ", $sformatf(
                "Passe %0d: enderecos limite 0x000, 0x003, 0x3FC e 0x3FF", pass), UVM_LOW)

            // 1. escreve os 4 limites
            foreach (bound_addrs[i])
                write_word(bound_addrs[i], make_pattern(bound_addrs[i], pass));

            // 2. le os 4 de volta e compara
            foreach (bound_addrs[i])
                check_word(bound_addrs[i], make_pattern(bound_addrs[i], pass));
        end
    endtask

endclass : mem_bound_seq