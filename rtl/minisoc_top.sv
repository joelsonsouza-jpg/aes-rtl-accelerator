
module minisoc_top (
    input  logic        clk,
    input  logic        rst_n,

    input  logic        spi_sclk,
    input  logic        spi_cs_n,
    input  logic        spi_mosi,
    output logic        spi_miso,

    input  logic        mem_clk,
    input  logic [31:0] mem_i_data,
    input  logic        mem_i_wr_en,
    input  logic [9:0]  mem_i_addr,
    output logic [31:0] mem_o_data
);

    // =====================================
    // Sinais internos
    // =====================================

    logic sys_clk;
    logic sys_rst_n;
    logic pll_locked;
    logic pll_enable;
    logic [1:0] pll_div_sel;

    logic [39:0] rx_frame;
    logic rx_valid;
    logic [31:0] read_data;
    logic read_valid;

    logic [127:0] cfg_key;
    logic [127:0] cfg_iv;
    logic [63:0] cfg_counter;
    logic [31:0] num_blocks;
    logic [2:0] mode;
    logic decrypt;

    logic aes_start;
    logic aes_start_sys;
    logic aes_busy;
    logic aes_done;
    logic aes_error;
    logic [8:0] blocks_done;

    logic mem_sel_aes;

    logic [9:0] aes_addr;
    logic [31:0] aes_wdata;
    logic [31:0] aes_rdata;
    logic aes_wr_en;

    // =====================================
    // SPI Front-End
    // =====================================

    minisoc_spi u_spi (
        .clk          (clk),
        .rst_n        (rst_n),
        .spi_sclk     (spi_sclk),
        .spi_cs_n     (spi_cs_n),
        .spi_mosi     (spi_mosi),
        .spi_miso     (spi_miso),
        .tx_data_i    (read_data),
        .rx_frame_o   (rx_frame),
        .rx_valid_o   (rx_valid)
    );

    // =====================================
    // Sincronizacao dos sinais de status
    // =====================================

    logic [11:0] status_meta;
    logic [11:0] status_sync;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            status_meta <= '0;
            status_sync <= '0;
        end
        else begin
            status_meta <= {
                blocks_done,
                aes_error,
                aes_done,
                aes_busy
            };

            status_sync <= status_meta;
        end
    end

    // =====================================
    // Banco de registradores SPI
    // =====================================

    minisoc_spi_regs u_spi_regs (
        .clk             (clk),
        .rst_n           (rst_n),
        .rx_frame_i      (rx_frame),
        .rx_valid_i      (rx_valid),

        .aes_busy_i      (status_sync[0]),
        .aes_done_i      (status_sync[1]),
        .aes_error_i     (status_sync[2]),
        .blocks_done_i   (status_sync[11:3]),
        .pll_locked_i    (pll_locked),

        .cfg_key_o       (cfg_key),
        .cfg_iv_o        (cfg_iv),
        .cfg_counter_o   (cfg_counter),
        .num_blocks_o    (num_blocks),

        .aes_start_o     (aes_start),
        .decrypt_o       (decrypt),
        .mode_o          (mode),

        .mem_sel_aes_o   (mem_sel_aes),
        .pll_enable_o    (pll_enable),
        .pll_div_sel_o   (pll_div_sel),

        .read_data_o     (read_data),
        .read_valid_o    (read_valid)
    );

    // =====================================
    // PLL Mock
    // =====================================

    minisoc_pll_mock u_pll (
        .clk        (clk),
        .rst_n      (rst_n),
        .enable_i   (pll_enable),
        .div_sel_i  (pll_div_sel),
        .sys_clk_o  (sys_clk),
        .locked_o   (pll_locked)
    );

    // =====================================
    // Reset do dominio do sistema
    // =====================================

    logic [2:0] reset_sync;
    logic reset_request_n;

    assign reset_request_n = rst_n & pll_locked;

    always_ff @(posedge sys_clk or
                negedge reset_request_n) begin

        if (!reset_request_n)
            reset_sync <= 3'b000;
        else
            reset_sync <= {reset_sync[1:0], 1'b1};
    end

    assign sys_rst_n = reset_sync[2];

    // =====================================
    // CDC do comando START
    // Sincronizacao por toggle
    // =====================================

    logic start_toggle;
    logic start_meta;
    logic start_sync;
    logic start_prev;

    always_ff @(posedge clk or
                negedge reset_request_n) begin

        if (!reset_request_n)
            start_toggle <= 1'b0;
        else if (aes_start &&
                 mem_sel_aes &&
                 !status_sync[0])
            start_toggle <= ~start_toggle;
    end

    always_ff @(posedge sys_clk or
                negedge sys_rst_n) begin

        if (!sys_rst_n) begin
            start_meta <= 1'b0;
            start_sync <= 1'b0;
            start_prev <= 1'b0;
        end
        else begin
            start_meta <= start_toggle;
            start_sync <= start_meta;
            start_prev <= start_sync;
        end
    end

    assign aes_start_sys = start_sync ^ start_prev;

    // =====================================
    // AES Engine
    // =====================================

    minisoc_aes_top u_aes (
        .clk            (sys_clk),
        .rst_n          (sys_rst_n),
        .start_i        (aes_start_sys),

        .cfg_key_i      (cfg_key),
        .cfg_iv_i       (cfg_iv),
        .cfg_counter_i  (cfg_counter),
        .num_blocks_i   (num_blocks),
        .mode_i         (mode),
        .decrypt_i      (decrypt),

        .mem_addr_o     (aes_addr),
        .mem_wdata_o    (aes_wdata),
        .mem_wr_en_o    (aes_wr_en),
        .mem_rdata_i    (aes_rdata),

        .busy_o         (aes_busy),
        .done_o         (aes_done),
        .error_o        (aes_error),
        .blocks_done_o  (blocks_done)
    );

    // =====================================
    // Memoria compartilhada
    // =====================================

    minisoc_memory u_memory (
        .mem_sel_aes  (mem_sel_aes),

        .mem_clk      (mem_clk),
        .mem_i_addr   (mem_i_addr),
        .mem_i_data   (mem_i_data),
        .mem_i_wr_en  (mem_i_wr_en),
        .mem_o_data   (mem_o_data),

        .aes_clk      (sys_clk),
        .aes_addr     (aes_addr),
        .aes_wdata    (aes_wdata),
        .aes_wr_en    (aes_wr_en),
        .aes_rdata    (aes_rdata)
    );

endmodule