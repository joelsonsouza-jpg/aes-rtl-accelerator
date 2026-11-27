
module minisoc_aes_top (
    input  logic         clk,
    input  logic         rst_n,
    input  logic         start_i,

    input  logic [127:0] cfg_key_i,
    input  logic [127:0] cfg_iv_i,
    input  logic [63:0]  cfg_counter_i,
    input  logic [31:0]  num_blocks_i,
    input  logic [2:0]   mode_i,
    input  logic         decrypt_i,

    // Interface com a memoria compartilhada
    output logic [9:0]   mem_addr_o,
    output logic [31:0]  mem_wdata_o,
    output logic         mem_wr_en_o,
    input  logic [31:0]  mem_rdata_i,

    // Sinais de status
    output logic         busy_o,
    output logic         done_o,
    output logic         error_o,
    output logic [8:0]   blocks_done_o
);

    typedef enum logic [3:0] {
        ST_IDLE,
        ST_READ_ADDR,
        ST_READ_WAIT,
        ST_READ_CAPTURE,
        ST_PREPARE,
        ST_AES_START,
        ST_AES_WAIT,
        ST_WRITE_SETUP,
        ST_WRITE_STROBE
    } state_t;

    state_t state_r;

    logic [127:0] key_r, iv_r;
    logic [63:0] counter_r;
    logic [31:0] num_blocks_r;
    logic [2:0] mode_r;
    logic decrypt_r;

    logic [7:0] block_idx_r;
    logic [1:0] word_idx_r;

    logic [127:0] read_block_r;
    logic [127:0] write_block_r;
    logic [127:0] chain_r;

    logic [9:0] mem_addr_r;
    logic [31:0] mem_wdata_r;
    logic mem_wr_en_r;

    logic [127:0] dp_input_r;
    logic dp_decrypt_r;
    logic [127:0] dp_output;
    logic dp_busy, dp_done;
    logic dp_start;

    assign mem_addr_o = mem_addr_r;
    assign mem_wdata_o = mem_wdata_r;
    assign mem_wr_en_o = mem_wr_en_r;

    assign dp_start = (state_r == ST_AES_START);

    // Datapath AES-128 da Semana 4
    minisoc_aes_dp u_dp (
        .clk       (clk),
        .rst_n     (rst_n),
        .start_i   (dp_start),
        .decrypt_i (dp_decrypt_r),
        .data_i    (dp_input_r),
        .key_i     (key_r),
        .data_o    (dp_output),
        .busy_o    (dp_busy),
        .done_o    (dp_done)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_r <= ST_IDLE;

            key_r <= '0;
            iv_r <= '0;
            counter_r <= '0;
            num_blocks_r <= '0;
            mode_r <= '0;
            decrypt_r <= 1'b0;

            block_idx_r <= '0;
            word_idx_r <= '0;

            read_block_r <= '0;
            write_block_r <= '0;
            chain_r <= '0;

            mem_addr_r <= '0;
            mem_wdata_r <= '0;
            mem_wr_en_r <= 1'b0;

            dp_input_r <= '0;
            dp_decrypt_r <= 1'b0;

            busy_o <= 1'b0;
            done_o <= 1'b0;
            error_o <= 1'b0;
            blocks_done_o <= '0;
        end
        else begin
            case (state_r)

                ST_IDLE: begin
                    mem_wr_en_r <= 1'b0;

                    if (start_i) begin
                        done_o <= 1'b0;
                        error_o <= 1'b0;
                        blocks_done_o <= '0;

                        // Semana 6: ECB, CBC e CTR
                        if (num_blocks_i < 32'd1 ||
                            num_blocks_i > 32'd256 ||
                            (mode_i != 3'b000 &&
                             mode_i != 3'b001 &&
                             mode_i != 3'b101)) begin

                            error_o <= 1'b1;
                            busy_o <= 1'b0;
                        end
                        else begin
                            key_r <= cfg_key_i;
                            iv_r <= cfg_iv_i;
                            counter_r <= cfg_counter_i;
                            num_blocks_r <= num_blocks_i;
                            mode_r <= mode_i;
                            decrypt_r <= decrypt_i;

                            chain_r <= cfg_iv_i;

                            block_idx_r <= '0;
                            word_idx_r <= '0;

                            busy_o <= 1'b1;
                            state_r <= ST_READ_ADDR;
                        end
                    end
                end

                // Define o endereco da palavra
                ST_READ_ADDR: begin
                    mem_addr_r <= {
                        block_idx_r, word_idx_r
                    };
                    mem_wr_en_r <= 1'b0;
                    state_r <= ST_READ_WAIT;
                end

                // Aguarda a leitura sincrona
                ST_READ_WAIT: begin
                    state_r <= ST_READ_CAPTURE;
                end

                // Armazena uma palavra de 32 bits
                ST_READ_CAPTURE: begin
                    read_block_r[
                        127 - 32*word_idx_r -: 32
                    ] <= mem_rdata_i;

                    if (word_idx_r == 2'd3) begin
                        state_r <= ST_PREPARE;
                    end
                    else begin
                        word_idx_r <= word_idx_r + 2'd1;
                        state_r <= ST_READ_ADDR;
                    end
                end

                // Prepara a entrada do AES
                ST_PREPARE: begin
                    dp_decrypt_r <= decrypt_r;

                    case (mode_r)

                        // ECB
                        3'b000: begin
                            dp_input_r <= read_block_r;
                        end

                        // CBC
                        3'b001: begin
                            if (decrypt_r)
                                dp_input_r <= read_block_r;
                            else
                                dp_input_r <=
                                    read_block_r ^ chain_r;
                        end

                        // CTR: utiliza sempre AES encrypt
                        3'b101: begin
                            dp_input_r <= iv_r ^ {
                                64'b0, counter_r
                            };
                            dp_decrypt_r <= 1'b0;
                        end

                        default: begin
                            dp_input_r <= '0;
                        end
                    endcase

                    state_r <= ST_AES_START;
                end

                // Envia um pulso START ao datapath
                ST_AES_START: begin
                    state_r <= ST_AES_WAIT;
                end

                // Aguarda o resultado do AES
                ST_AES_WAIT: begin
                    if (dp_done) begin

                        case (mode_r)

                            // ECB
                            3'b000: begin
                                write_block_r <= dp_output;
                            end

                            // CBC
                            3'b001: begin
                                if (decrypt_r) begin
                                    write_block_r <=
                                        dp_output ^ chain_r;
                                    chain_r <= read_block_r;
                                end
                                else begin
                                    write_block_r <= dp_output;
                                    chain_r <= dp_output;
                                end
                            end

                            // CTR
                            3'b101: begin
                                write_block_r <=
                                    read_block_r ^ dp_output;
                                counter_r <= counter_r + 64'd1;
                            end

                            default: begin
                                write_block_r <= '0;
                            end
                        endcase

                        word_idx_r <= '0;
                        state_r <= ST_WRITE_SETUP;
                    end
                end

                // Prepara escrita na memoria
                ST_WRITE_SETUP: begin
                    mem_addr_r <= {
                        block_idx_r, word_idx_r
                    };

                    mem_wdata_r <= write_block_r[
                        127 - 32*word_idx_r -: 32
                    ];

                    mem_wr_en_r <= 1'b1;
                    state_r <= ST_WRITE_STROBE;
                end

                // Escrita ocorre na borda deste estado
                ST_WRITE_STROBE: begin
                    mem_wr_en_r <= 1'b0;

                    if (word_idx_r == 2'd3) begin

                        blocks_done_o <=
                            {1'b0, block_idx_r} + 9'd1;

                        if (({24'b0, block_idx_r} +
                             32'd1) == num_blocks_r) begin

                            busy_o <= 1'b0;
                            done_o <= 1'b1;
                            state_r <= ST_IDLE;
                        end
                        else begin
                            block_idx_r <=
                                block_idx_r + 8'd1;
                            word_idx_r <= '0;
                            state_r <= ST_READ_ADDR;
                        end
                    end
                    else begin
                        word_idx_r <= word_idx_r + 2'd1;
                        state_r <= ST_WRITE_SETUP;
                    end
                end

                default: begin
                    state_r <= ST_IDLE;
                end

            endcase
        end
    end

endmodule
