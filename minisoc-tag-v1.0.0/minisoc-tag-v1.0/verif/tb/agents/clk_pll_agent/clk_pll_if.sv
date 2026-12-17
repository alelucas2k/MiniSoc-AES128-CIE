interface clk_pll_if;
    timeunit 1ps;
    timeprecision 1ps;

    //clk de referencia
    //2ghz -> periodo de 500 ps -> semiperiodo de 250ps
    logic clk = 1'b0;
    bit clk_en = 1'b1;
    time half_period_ps = 250ps;

    //sinais do dut
    logic rst_n;
    logic pll_enable;
    logic [1:0] pll_div_sel;
    logic pll_locked;
    logic sys_clk;
    logic sys_rst_n;

    //gerador fisico do clk alwayson
    always begin
        #(half_period_ps);
        if(clk_en)
            clk = ~clk;
        else
            clk = 1'b0;
    end
 
    property p_sys_clk_gated_until_lock;
        @(posedge clk) disable iff (rst_n !== 1'b1)
        (!pll_locked) |-> (sys_clk === 1'b0);
    endproperty

    a_sys_clk_gated_until_lock: assert property (p_sys_clk_gated_until_lock)
        else $error("A-02: sys_clk ativo com PLL_LOCKED=0 -- viola o REQ-PLL-01");
    c_pll_not_locked: cover property (@(posedge clk) disable iff (rst_n !== 1'b1) (!pll_locked));

endinterface: clk_pll_if
