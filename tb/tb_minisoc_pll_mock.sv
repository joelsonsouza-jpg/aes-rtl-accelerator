
`timescale 1ns/1ps

module tb_minisoc_pll_mock;

    logic clk = 0;
    logic rst_n;
    logic enable_i;
    logic [1:0] div_sel_i;
    logic sys_clk_o;
    logic locked_o;

    // Clock de referencia: 2 GHz
    // Periodo = 0,5 ns
    always #0.25 clk = ~clk;

    minisoc_pll_mock dut (
        .clk(clk),
        .rst_n(rst_n),
        .enable_i(enable_i),
        .div_sel_i(div_sel_i),
        .sys_clk_o(sys_clk_o),
        .locked_o(locked_o)
    );

    // Verifica um divisor
    task automatic test_div(
        input logic [1:0] sel,
        input realtime expected_period
    );
        realtime t1, t2;
        realtime measured_period;
        integer cycles;

        // Desabilita o PLL
        @(negedge clk);
        enable_i = 1'b0;
        div_sel_i = sel;

        repeat (5) @(negedge clk);

        if (locked_o !== 1'b0 ||
            sys_clk_o !== 1'b0)
            $fatal(1, "ERRO: PLL nao desabilitou");

        // Habilita novamente
        enable_i = 1'b1;
        cycles = 0;

        // Aguarda PLL_LOCKED com limite de espera
        while (!locked_o && cycles < 50) begin
            @(negedge clk);
            cycles++;

            if (!locked_o && sys_clk_o !== 1'b0)
                $fatal(1, "ERRO: clock antes do lock");
        end

        if (!locked_o)
            $fatal(1, "ERRO: PLL nao atingiu lock");

        $display("PASS: PLL_LOCKED - divisor /%0d",
                 (1 << sel));

        // Aguarda estabilizar a contagem
        repeat (4) @(posedge sys_clk_o);

        // Mede o periodo entre duas bordas de subida
        t1 = $realtime;
        @(posedge sys_clk_o);
        t2 = $realtime;

        measured_period = t2 - t1;

        if (measured_period < expected_period - 0.001 ||
            measured_period > expected_period + 0.001)
            $fatal(1,
                "ERRO divisor /%0d: periodo=%0.3f ns",
                (1 << sel), measured_period);

        $display(
            "PASS: Divisor /%0d - periodo=%0.3f ns",
            (1 << sel), measured_period
        );

        // Confirma bloqueio ao desabilitar
        @(negedge clk);
        enable_i = 1'b0;
        #0.001;

        if (locked_o !== 1'b0 ||
            sys_clk_o !== 1'b0)
            $fatal(1, "ERRO: clock nao bloqueado");

        $display("PASS: Clock bloqueado - divisor /%0d",
                 (1 << sel));
    endtask

    initial begin
        rst_n = 1'b0;
        enable_i = 1'b0;
        div_sel_i = 2'b00;

        #2;
        rst_n = 1'b1;

        // Referencia: 2 GHz
        // Periodos esperados em ns

        test_div(2'b00, 0.5);  // /1 = 2 GHz
        test_div(2'b01, 1.0);  // /2 = 1 GHz
        test_div(2'b10, 2.0);  // /4 = 500 MHz
        test_div(2'b11, 4.0);  // /8 = 250 MHz

        $display("--------------------------------");
        $display("PASS: Todos os testes do PLL mock");
        $display("--------------------------------");

        $finish;
    end

endmodule
