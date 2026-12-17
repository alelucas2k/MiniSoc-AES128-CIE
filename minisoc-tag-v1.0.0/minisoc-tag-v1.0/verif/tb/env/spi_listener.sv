class spi_listener extends uvm_subscriber #(spi_seq_item);
    `uvm_component_utils(spi_listener)

    int count = 0; // quantidade de frames observados ate agora

    function new(string name = "spi_listener", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // Chamada automaticamente a cada ap.write() do monitor
    virtual function void write(spi_seq_item t);
        count++;
        `uvm_info("SPI_LISTENER", $sformatf(
            "Monitor capturou frame SPI #%0d. Item:", count), UVM_LOW)
        t.print();
    endfunction

endclass : spi_listener
