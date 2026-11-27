
module minisoc_spi_regs (
    input  logic         clk,
    input  logic         rst_n,

    // Quadro recebido pelo SPI
    input  logic [39:0]  rx_frame_i,
    input  logic         rx_valid_i,

    // Status do AES e do PLL
    input  logic         aes_busy_i,
    input  logic         aes_done_i,
    input  logic         aes_error_i,
    input  logic [8:0]   blocks_done_i,
    input  logic         pll_locked_i,

    // Configuracoes armazenadas
    output logic [127:0] cfg_key_o,
    output logic [127:0] cfg_iv_o,
    output logic [63:0]  cfg_counter_o,
    output logic [31:0]  num_blocks_o,

    // Controle do AES
    output logic         aes_start_o,
    output logic         decrypt_o,
    output logic [2:0]   mode_o,

    // Controle do sistema
    output logic         mem_sel_aes_o,
    output logic         pll_enable_o,
    output logic [1:0]   pll_div_sel_o,

    // Dados para leitura SPI
    output logic [31:0]  read_data_o,
    output logic         read_valid_o
);

    logic [31:0] read_mux;

    // Selecao do registrador para leitura
    always_comb begin
        read_mux = 32'h00000000;

        case (rx_frame_i[38:33])

            // Chave AES-128
            6'h00: read_mux = cfg_key_o[127:96];
            6'h01: read_mux = cfg_key_o[95:64];
            6'h02: read_mux = cfg_key_o[63:32];
            6'h03: read_mux = cfg_key_o[31:0];

            // Vetor de inicializacao
            6'h04: read_mux = cfg_iv_o[127:96];
            6'h05: read_mux = cfg_iv_o[95:64];
            6'h06: read_mux = cfg_iv_o[63:32];
            6'h07: read_mux = cfg_iv_o[31:0];

            // Contador
            6'h08: read_mux = cfg_counter_o[63:32];
            6'h09: read_mux = cfg_counter_o[31:0];

            // Quantidade de blocos
            6'h0A: read_mux = num_blocks_o;

            // Controle AES
            // START e pulso e nao fica armazenado
            6'h0B: read_mux = {
                27'b0,
                mode_o,
                decrypt_o,
                1'b0
            };

            // Status AES: somente leitura
            6'h0C: read_mux = {
                20'b0,
                blocks_done_i,
                aes_error_i,
                aes_done_i,
                aes_busy_i
            };

            // Versao do modelo
            6'h0D: read_mux = 32'h00010000;

            // Controle do sistema
            6'h0E: read_mux = {
                28'b0,
                pll_div_sel_o,
                pll_enable_o,
                mem_sel_aes_o
            };

            // Status do PLL: somente leitura
            6'h0F: read_mux = {
                31'b0,
                pll_locked_i
            };

            default: read_mux = 32'h00000000;

        endcase
    end

    // Escrita e solicitacao de leitura
    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            cfg_key_o     <= '0;
            cfg_iv_o      <= '0;
            cfg_counter_o <= '0;
            num_blocks_o  <= '0;

            aes_start_o   <= 1'b0;
            decrypt_o     <= 1'b0;
            mode_o        <= 3'b000;

            mem_sel_aes_o <= 1'b0;
            pll_enable_o  <= 1'b0;
            pll_div_sel_o <= 2'b00;

            read_data_o   <= '0;
            read_valid_o  <= 1'b0;
        end
        else begin

            // Pulsos de um ciclo de clk
            aes_start_o  <= 1'b0;
            read_valid_o <= 1'b0;

            // Processa apenas quadros validos
            // RSV deve ser zero
            if (rx_valid_i && !rx_frame_i[32]) begin

                // RWb = 0: escrita
                if (!rx_frame_i[39]) begin

                    case (rx_frame_i[38:33])

                        // KEY0 a KEY3
                        6'h00:
                            cfg_key_o[127:96] <= rx_frame_i[31:0];

                        6'h01:
                            cfg_key_o[95:64] <= rx_frame_i[31:0];

                        6'h02:
                            cfg_key_o[63:32] <= rx_frame_i[31:0];

                        6'h03:
                            cfg_key_o[31:0] <= rx_frame_i[31:0];

                        // IV0 a IV3
                        6'h04:
                            cfg_iv_o[127:96] <= rx_frame_i[31:0];

                        6'h05:
                            cfg_iv_o[95:64] <= rx_frame_i[31:0];

                        6'h06:
                            cfg_iv_o[63:32] <= rx_frame_i[31:0];

                        6'h07:
                            cfg_iv_o[31:0] <= rx_frame_i[31:0];

                        // COUNTER_HI e COUNTER_LO
                        6'h08:
                            cfg_counter_o[63:32] <= rx_frame_i[31:0];

                        6'h09:
                            cfg_counter_o[31:0] <= rx_frame_i[31:0];

                        // NUM_BLOCKS
                        6'h0A:
                            num_blocks_o <= rx_frame_i[31:0];

                        // AES_CONTROL
                        6'h0B: begin
                            aes_start_o <= rx_frame_i[0];
                            decrypt_o   <= rx_frame_i[1];
                            mode_o      <= rx_frame_i[4:2];
                        end

                        // SYSTEM_CONTROL
                        6'h0E: begin
                            mem_sel_aes_o <= rx_frame_i[0];
                            pll_enable_o  <= rx_frame_i[1];
                            pll_div_sel_o <= rx_frame_i[3:2];
                        end

                        // Registradores somente leitura
                        // nao recebem escritas

                    endcase
                end

                // RWb = 1: solicitacao de leitura
                else begin
                    read_data_o  <= read_mux;
                    read_valid_o <= 1'b1;
                end

            end
        end
    end

endmodule
