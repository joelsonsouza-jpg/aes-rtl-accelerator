
`timescale 1ns/1ps

module minisoc_top_tb;

    logic clk = 0;
    logic rst_n = 1;

    logic spi_sclk = 0;
    logic spi_cs_n = 1;
    logic spi_mosi = 0;
    wire spi_miso;

    logic mem_clk = 0;
    logic [31:0] mem_i_data = 0;
    logic mem_i_wr_en = 0;
    logic [9:0] mem_i_addr = 0;
    wire [31:0] mem_o_data;

    logic [31:0] status;
    logic [31:0] word_data;
    logic [127:0] result;

    // Clock de referencia: 2 GHz
    always #0.25 clk = ~clk;

    // Clock da memoria: 200 MHz
    always #2.5 mem_clk = ~mem_clk;

    minisoc_top dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .spi_sclk     (spi_sclk),
        .spi_cs_n     (spi_cs_n),
        .spi_mosi     (spi_mosi),
        .spi_miso     (spi_miso),
        .mem_clk      (mem_clk),
        .mem_i_data   (mem_i_data),
        .mem_i_wr_en  (mem_i_wr_en),
        .mem_i_addr   (mem_i_addr),
        .mem_o_data   (mem_o_data)
    );

    // Transacao SPI: 40 bits, 25 MHz
    task automatic spi_transfer(
        input  logic [39:0] tx,
        output logic [39:0] rx
    );
        rx = '0;
        spi_cs_n = 0;

        for (int i = 39; i >= 0; i--) begin
            spi_mosi = tx[i];

            #20;
            spi_sclk = 1;
            rx[i] = spi_miso;

            #20;
            spi_sclk = 0;
        end

        #20;
        spi_cs_n = 1;
        #40;
    endtask

    // Escrita de registrador SPI
    task automatic spi_write(
        input logic [5:0] addr,
        input logic [31:0] data
    );
        logic [39:0] dummy;

        spi_transfer(
            {1'b0, addr, 1'b0, data},
            dummy
        );
    endtask

    // Leitura de registrador SPI
    task automatic spi_read(
        input  logic [5:0] addr,
        output logic [31:0] data
    );
        logic [39:0] rx;

        spi_transfer(
            {1'b1, addr, 1'b0, 32'b0},
            rx
        );

        spi_transfer(
            40'h7E00000000,
            rx
        );

        data = rx[31:0];
    endtask

    // Escrita na memoria
    task automatic mem_write(
        input logic [9:0] addr,
        input logic [31:0] data
    );
        @(negedge mem_clk);

        mem_i_addr  = addr;
        mem_i_data  = data;
        mem_i_wr_en = 1;

        @(negedge mem_clk);
        mem_i_wr_en = 0;
    endtask

    // Leitura da memoria
    task automatic mem_read(
        input  logic [9:0] addr,
        output logic [31:0] data
    );
        @(negedge mem_clk);

        mem_i_addr  = addr;
        mem_i_wr_en = 0;

        @(posedge mem_clk);
        #0.1;

        data = mem_o_data;
    endtask

    initial begin

        $dumpfile("minisoc_top.vcd");
        $dumpvars(0, minisoc_top_tb);

        #1;
        rst_n = 0;

        #20;
        rst_n = 1;

        #20;

        // =================================
        // Carregamento do plaintext
        // =================================

        mem_write(10'd0, 32'h00112233);
        mem_write(10'd1, 32'h44556677);
        mem_write(10'd2, 32'h8899AABB);
        mem_write(10'd3, 32'hCCDDEEFF);

        // =================================
        // Configuracao da chave AES-128
        // =================================

        spi_write(6'h00, 32'h00010203);
        spi_write(6'h01, 32'h04050607);
        spi_write(6'h02, 32'h08090A0B);
        spi_write(6'h03, 32'h0C0D0E0F);

        // Um bloco de 128 bits
        spi_write(6'h0A, 32'd1);

        // ECB, encrypt, sem START
        spi_write(6'h0B, 32'h00000000);

        // PLL habilitado, divisor /8
        // Memoria sob controle externo
        spi_write(6'h0E, 32'h0000000E);

        // Aguarda PLL_LOCKED
        status = 0;

        repeat (20) begin
            spi_read(6'h0F, status);

            if (status[0])
                break;
        end

        if (status[0] !== 1'b1)
            $fatal(1, "FAIL: PLL nao locked");

        $display("PASS: PLL locked");

        // Transfere memoria para o AES
        spi_write(6'h0E, 32'h0000000F);

        // Inicia criptografia
        spi_write(6'h0B, 32'h00000001);

        // Aguarda conclusao
        status = 0;

        repeat (100) begin
            spi_read(6'h0C, status);

            if (status[2])
                $fatal(1, "FAIL: AES ERROR");

            if (status[1])
                break;
        end

        if (status[1] !== 1'b1)
            $fatal(1, "FAIL: AES timeout");

        if (status[11:3] !== 9'd1)
            $fatal(1, "FAIL: BLOCKS_DONE");

        $display("PASS: AES DONE");

        // Devolve memoria ao usuario
        spi_write(6'h0E, 32'h0000000E);

        // Recupera resultado
        for (int i = 0; i < 4; i++) begin
            mem_read(i[9:0], word_data);

            result[127-i*32 -: 32] = word_data;
        end

        $display("Resultado: %032h", result);

        if (result !==
            128'h69C4E0D86A7B0430D8CDB78070B4C55A)
            $fatal(1, "FAIL: ciphertext incorreto");

        $display("PASS: Integracao MiniSoC AES W07");

        $finish;
    end

    // Timeout global
    initial begin
        #1000000;
        $fatal(1, "FAIL: Timeout global");
    end

endmodule