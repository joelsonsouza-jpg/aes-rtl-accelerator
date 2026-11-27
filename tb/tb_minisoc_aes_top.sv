`timescale 1ns/1ps

module tb_minisoc_aes_top;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic start_i = 1'b0;
    logic [127:0] cfg_key_i = 128'h000102030405060708090A0B0C0D0E0F;
    logic [127:0] cfg_iv_i  = 128'h0F0E0D0C0B0A09080706050403020100;
    logic [63:0] cfg_counter_i = 64'd3;
    logic [31:0] num_blocks_i = 32'd1;
    logic [2:0] mode_i = 3'b000;
    logic decrypt_i = 1'b0;

    logic [9:0] aes_addr;
    logic [31:0] aes_wdata, aes_rdata;
    logic aes_wr_en;
    logic busy_o, done_o, error_o;
    logic [8:0] blocks_done_o;

    logic mem_sel_aes = 1'b0;
    logic mem_clk = 1'b0;
    logic [9:0] mem_i_addr = '0;
    logic [31:0] mem_i_data = '0;
    logic mem_i_wr_en = 1'b0;
    logic [31:0] mem_o_data;

    always #5 clk = ~clk;

    minisoc_aes_top u_aes (
        .clk(clk), .rst_n(rst_n), .start_i(start_i),
        .cfg_key_i(cfg_key_i), .cfg_iv_i(cfg_iv_i),
        .cfg_counter_i(cfg_counter_i), .num_blocks_i(num_blocks_i),
        .mode_i(mode_i), .decrypt_i(decrypt_i),
        .mem_addr_o(aes_addr), .mem_wdata_o(aes_wdata),
        .mem_wr_en_o(aes_wr_en), .mem_rdata_i(aes_rdata),
        .busy_o(busy_o), .done_o(done_o), .error_o(error_o),
        .blocks_done_o(blocks_done_o)
    );

    minisoc_memory u_mem (
        .mem_sel_aes(mem_sel_aes),
        .mem_clk(mem_clk), .mem_i_addr(mem_i_addr),
        .mem_i_data(mem_i_data), .mem_i_wr_en(mem_i_wr_en),
        .mem_o_data(mem_o_data),
        .aes_clk(clk), .aes_addr(aes_addr),
        .aes_wdata(aes_wdata), .aes_wr_en(aes_wr_en),
        .aes_rdata(aes_rdata)
    );

    // Dados deterministas: o primeiro bloco e o vetor FIPS-197 C.1.
    function automatic logic [31:0] plain_word(input integer index);
        logic [31:0] base_word;
        case (index % 4)
            0: base_word = 32'h00112233;
            1: base_word = 32'h44556677;
            2: base_word = 32'h8899AABB;
            default: base_word = 32'hCCDDEEFF;
        endcase
        plain_word = base_word ^ ((index / 4) * 32'h01010101);
    endfunction

    // Referencia externa gerada pelo modelo Python independente.
    // Organizada por modo: ECB [0:1023], CBC [1024:2047], CTR [2048:3071].
    logic [31:0] golden_words [0:3071];

    function automatic integer golden_offset(input logic [2:0] mode);
        case (mode)
            3'b000: golden_offset = 0;
            3'b001: golden_offset = 1024;
            3'b101: golden_offset = 2048;
            default: golden_offset = 0;
        endcase
    endfunction

    task automatic ext_write(input logic [9:0] addr,
                             input logic [31:0] data);
        mem_i_addr = addr;
        mem_i_data = data;
        mem_i_wr_en = 1'b1;
        #1 mem_clk = 1'b1;
        #1 mem_clk = 1'b0;
        mem_i_wr_en = 1'b0;
    endtask

    task automatic ext_read(input logic [9:0] addr,
                            output logic [31:0] data);
        mem_i_addr = addr;
        mem_i_wr_en = 1'b0;
        #1 mem_clk = 1'b1;
        #0.1 data = mem_o_data;
        #0.9 mem_clk = 1'b0;
    endtask

    task automatic start_operation(
        input logic [2:0] new_mode,
        input logic new_decrypt,
        input integer n
    );
        // Troca de ownership com os dois clocks em nivel baixo.
        @(negedge clk);
        mem_sel_aes = 1'b1;
        mode_i = new_mode;
        decrypt_i = new_decrypt;
        num_blocks_i = n;
        start_i = 1'b1;
        @(negedge clk) start_i = 1'b0;
    endtask

    task automatic wait_done(input integer n);
        integer timeout;
        timeout = 0;
        while (done_o !== 1'b1 && timeout < n*100 + 100) begin
            @(negedge clk) timeout++;
        end
        if (done_o !== 1'b1)
            $fatal(1, "ERRO: timeout AES, n=%0d", n);
        if (error_o !== 1'b0 || busy_o !== 1'b0 ||
            blocks_done_o !== n)
            $fatal(1, "ERRO: status AES, n=%0d, count=%0d, error=%b",
                   n, blocks_done_o, error_o);
    endtask

    task automatic test_case(input logic [2:0] m, input integer n);
        logic [31:0] word_read;
        integer i;

        // Inicializa 1, 2 ou 256 blocos por MEMORY DATA.
        @(negedge clk) mem_sel_aes = 1'b0;
        for (i = 0; i < 4*n; i++)
            ext_write(i[9:0], plain_word(i));

        // Compara palavra por palavra com o modelo Python independente.
        start_operation(m, 1'b0, n);
        wait_done(n);
        @(negedge clk) mem_sel_aes = 1'b0;
        for (i = 0; i < 4*n; i++) begin
            ext_read(i[9:0], word_read);
            if (word_read !== golden_words[golden_offset(m) + i])
                $fatal(1, "ERRO ENCRYPT: modo=%0d n=%0d word=%0d esperado=%08h lido=%08h",
                       m, n, i, golden_words[golden_offset(m) + i], word_read);
        end
        $display("PASS: Encrypt modo=%0d blocos=%0d", m, n);

        // Decifra a memoria resultante e compara cada palavra.
        start_operation(m, 1'b1, n);
        wait_done(n);
        @(negedge clk) mem_sel_aes = 1'b0;
        for (i = 0; i < 4*n; i++) begin
            ext_read(i[9:0], word_read);
            if (word_read !== plain_word(i))
                $fatal(1, "ERRO DECRYPT: modo=%0d n=%0d word=%0d esperado=%08h lido=%08h",
                       m, n, i, plain_word(i), word_read);
        end
        $display("PASS: Decrypt modo=%0d blocos=%0d", m, n);
    endtask

    task automatic invalid_case(
        input logic [2:0] m,
        input integer n
    );
        start_operation(m, 1'b0, n);
        #0.001;
        if (error_o !== 1'b1 || busy_o !== 1'b0 ||
            done_o !== 1'b0 || blocks_done_o !== 0)
            $fatal(1, "ERRO: configuracao invalida modo=%0d n=%0d", m, n);
        $display("PASS: Configuracao invalida modo=%0d blocos=%0d", m, n);
    endtask

    initial begin
        $readmemh("../../../tb/aes_w06_golden.hex", golden_words);
        #2 rst_n = 1'b1;

        test_case(3'b000, 1);
        test_case(3'b000, 2);
        test_case(3'b000, 256);

        test_case(3'b001, 1);
        test_case(3'b001, 2);
        test_case(3'b001, 256);

        test_case(3'b101, 1);
        test_case(3'b101, 2);
        test_case(3'b101, 256);

        invalid_case(3'b000, 0);
        invalid_case(3'b000, 257);
        invalid_case(3'b110, 1);

        $display("-------------------------------------------");
        $display("PASS: Todos os testes do AES Engine W06");
        $display("-------------------------------------------");
        $finish;
    end
endmodule
