
`timescale 1ns/1ps

module tb_minisoc_spi;

    logic clk = 0;
    logic rst_n;
    logic spi_sclk;
    logic spi_cs_n;
    logic spi_mosi;

    logic [39:0] rx_frame_o;
    logic rx_valid_o;

    integer valid_count = 0;

    // Clock de controle
    always #5 clk = ~clk;

    // Quadro: escrita no registrador KEY0
    localparam logic [39:0] TEST_FRAME = {
        1'b0,          // WRITE
        6'h00,         // Endereco KEY0
        1'b0,          // Reservado
        32'h00010203  // Dado
    };

    minisoc_spi dut (
        .clk(clk),
        .rst_n(rst_n),
        .spi_sclk(spi_sclk),
        .spi_cs_n(spi_cs_n),
        .spi_mosi(spi_mosi),
        .rx_frame_o(rx_frame_o),
        .rx_valid_o(rx_valid_o)
    );

    initial begin
        rst_n = 0;
        spi_sclk = 0;
        spi_cs_n = 1;
        spi_mosi = 0;

        repeat (4) @(negedge clk);
        rst_n = 1;

        // Inicia uma transacao SPI
        @(negedge clk);
        spi_cs_n = 0;

        // Envia 40 bits, do MSB ao LSB
        for (int i = 39; i >= 0; i--) begin
            spi_mosi = TEST_FRAME[i];

            #20 spi_sclk = 1;
            #20 spi_sclk = 0;
        end

        spi_cs_n = 1;

        repeat (10) @(negedge clk);

        if (valid_count != 1)
            $fatal(1, "ERRO: quantidade de frames incorreta");

        $display("PASS: Recepcao SPI - 40 bits corretos");
        $finish;
    end

    // Verifica o quadro recebido
    always @(posedge clk) begin
        if (rst_n && rx_valid_o) begin

            if (rx_frame_o !== TEST_FRAME)
                $fatal(1, "ERRO: frame SPI incorreto");

            valid_count = valid_count + 1;

            $display("Frame recebido: %010h", rx_frame_o);
        end
    end

endmodule
