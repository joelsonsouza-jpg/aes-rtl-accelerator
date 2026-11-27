
module minisoc_spi (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        spi_sclk,
    input  logic        spi_cs_n,
    input  logic        spi_mosi,
    input  logic [31:0] tx_data_i,

    output logic        spi_miso,
    output logic [39:0] rx_frame_o,
    output logic        rx_valid_o
);

    logic [39:0] shift_spi;
    logic [39:0] frame_hold_spi;
    logic [5:0]  bit_count;

    logic frame_toggle_spi;
    logic toggle_meta;
    logic toggle_sync;
    logic toggle_prev;
    logic tx_is_nop;

    // Contador de bits da transacao SPI
    always_ff @(posedge spi_sclk or
                posedge spi_cs_n or
                negedge rst_n) begin

        if (!rst_n)
            bit_count <= 6'd0;
        else if (spi_cs_n)
            bit_count <= 6'd0;
        else if (bit_count < 6'd40)
            bit_count <= bit_count + 6'd1;
    end

    // Recepcao SPI: MOSI amostrado na borda de subida
    always_ff @(posedge spi_sclk or negedge rst_n) begin

        if (!rst_n) begin
            shift_spi        <= '0;
            frame_hold_spi   <= '0;
            frame_toggle_spi <= 1'b0;
        end
        else if (!spi_cs_n && bit_count < 6'd40) begin

            shift_spi <= {shift_spi[38:0], spi_mosi};

            // Quadro completo apos 40 bits
            if (bit_count == 6'd39) begin
                frame_hold_spi <= {shift_spi[38:0], spi_mosi};
                frame_toggle_spi <= ~frame_toggle_spi;
            end
        end
    end

    // Sincronizacao do evento no dominio clk
    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            toggle_meta <= 1'b0;
            toggle_sync <= 1'b0;
            toggle_prev <= 1'b0;
            rx_frame_o  <= '0;
            rx_valid_o  <= 1'b0;
        end
        else begin
            toggle_meta <= frame_toggle_spi;
            toggle_sync <= toggle_meta;
            toggle_prev <= toggle_sync;

            rx_valid_o <= 1'b0;

            if (toggle_sync != toggle_prev) begin
                rx_frame_o <= frame_hold_spi;
                rx_valid_o <= 1'b1;
            end
        end
    end

    // Identificacao do quadro NOP:
    // RWb = 0, ADDR = 0x3F, RSV = 0
    // Cabecalho = 8'h7E
    always_ff @(posedge spi_sclk or
                posedge spi_cs_n or
                negedge rst_n) begin

        if (!rst_n || spi_cs_n)
            tx_is_nop <= 1'b0;
        else if (bit_count == 6'd7)
            tx_is_nop <=
                ({shift_spi[6:0], spi_mosi} == 8'h7E);
    end

    // Transmissao SPI Mode 0
    // MISO atualizado na borda de descida
    // Os 32 bits de resposta sao enviados apos o cabecalho
    always_ff @(negedge spi_sclk or
                posedge spi_cs_n or
                negedge rst_n) begin

        if (!rst_n || spi_cs_n) begin
            spi_miso <= 1'b0;
        end
        else if (tx_is_nop &&
                 bit_count >= 6'd8 &&
                 bit_count < 6'd40) begin

            spi_miso <= tx_data_i[6'd39 - bit_count];

        end
        else begin
            spi_miso <= 1'b0;
        end
    end

endmodule
