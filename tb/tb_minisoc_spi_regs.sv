
`timescale 1ns/1ps

module tb_minisoc_spi_regs;

    logic clk = 0;
    logic rst_n;
    logic spi_sclk, spi_cs_n, spi_mosi, spi_miso;

    logic [39:0] rx_frame;
    logic rx_valid;

    logic [127:0] cfg_key, cfg_iv;
    logic [63:0] cfg_counter;
    logic [31:0] num_blocks;

    logic aes_start, decrypt;
    logic [2:0] mode;
    logic mem_sel_aes, pll_enable;
    logic [1:0] pll_div_sel;

    logic [31:0] read_data;
    logic read_valid;

    logic aes_busy, aes_done, aes_error;
    logic [8:0] blocks_done;

    logic pll_locked;
    logic sys_clk;

    integer start_count = 0;
    integer read_count = 0;

    // Clock de referencia de 2 GHz
    always #0.25 clk = ~clk;

    // Interface SPI
    minisoc_spi u_spi (
        .clk(clk),
        .rst_n(rst_n),
        .spi_sclk(spi_sclk),
        .spi_cs_n(spi_cs_n),
        .spi_mosi(spi_mosi),
        .tx_data_i(read_data),
        .spi_miso(spi_miso),
        .rx_frame_o(rx_frame),
        .rx_valid_o(rx_valid)
    );

    // Banco de registradores
    minisoc_spi_regs u_regs (
        .clk(clk),
        .rst_n(rst_n),

        .rx_frame_i(rx_frame),
        .rx_valid_i(rx_valid),

        .aes_busy_i(aes_busy),
        .aes_done_i(aes_done),
        .aes_error_i(aes_error),
        .blocks_done_i(blocks_done),
        .pll_locked_i(pll_locked),

        .cfg_key_o(cfg_key),
        .cfg_iv_o(cfg_iv),
        .cfg_counter_o(cfg_counter),
        .num_blocks_o(num_blocks),

        .aes_start_o(aes_start),
        .decrypt_o(decrypt),
        .mode_o(mode),

        .mem_sel_aes_o(mem_sel_aes),
        .pll_enable_o(pll_enable),
        .pll_div_sel_o(pll_div_sel),

        .read_data_o(read_data),
        .read_valid_o(read_valid)
    );

    // PLL mock controlado pelos registradores SPI
    minisoc_pll_mock u_pll (
        .clk(clk),
        .rst_n(rst_n),
        .enable_i(pll_enable),
        .div_sel_i(pll_div_sel),
        .sys_clk_o(sys_clk),
        .locked_o(pll_locked)
    );

    // Monitora eventos de leitura e START
    always @(posedge clk) begin
        if (rst_n) begin
            if (read_valid)
                read_count <= read_count + 1;

            if (aes_start)
                start_count <= start_count + 1;
        end
    end

    // Envia um quadro SPI de 40 bits
    task automatic spi_send(
        input logic [39:0] frame
    );
        @(negedge clk) spi_cs_n = 1'b0;

        for (int i = 39; i >= 0; i--) begin
            spi_mosi = frame[i];

            #20 spi_sclk = 1'b1;
            #20 spi_sclk = 1'b0;
        end

        spi_cs_n = 1'b1;
        spi_mosi = 1'b0;

        repeat (8) @(negedge clk)
            spi_mosi = 1'b0;
    endtask

    // Escrita de registrador
    task automatic spi_write(
        input logic [5:0] addr,
        input logic [31:0] data
    );
        spi_send({1'b0, addr, 1'b0, data});
    endtask

    // Segunda transacao de leitura: NOP 0x3F
    task automatic spi_read_nop(
        output logic [31:0] response
    );
        logic [39:0] nop_frame;

        nop_frame = {1'b0, 6'h3F, 1'b0, 32'h0};
        response = '0;

        @(negedge clk) spi_cs_n = 1'b0;

        for (int i = 39; i >= 0; i--) begin
            spi_mosi = nop_frame[i];

            #20 spi_sclk = 1'b1;

            if (i <= 31)
                response[i] = spi_miso;

            #20 spi_sclk = 1'b0;
        end

        spi_cs_n = 1'b1;
        spi_mosi = 1'b0;

        repeat (8) @(negedge clk)
            spi_mosi = 1'b0;
    endtask

    // Leitura completa em duas transacoes
    task automatic spi_read(
        input logic [5:0] addr,
        output logic [31:0] response
    );
        integer previous_reads;

        previous_reads = read_count;

        spi_send({1'b1, addr, 1'b0, 32'h0});

        if (read_count != previous_reads + 1)
            $fatal(1, "ERRO: solicitacao de leitura");

        spi_read_nop(response);
    endtask

    // Verifica escrita e leitura de registrador R/W
    task automatic check_rw(
        input logic [5:0] addr,
        input logic [31:0] expected,
        input string name
    );
        logic [31:0] received;

        spi_write(addr, expected);
        spi_read(addr, received);

        if (received !== expected)
            $fatal(1,
                "ERRO %s: esperado=%08h recebido=%08h",
                name, expected, received);

        $display("PASS: %s", name);
    endtask

    // Verifica registrador somente leitura
    task automatic check_ro(
        input logic [5:0] addr,
        input logic [31:0] expected,
        input string name
    );
        logic [31:0] received;

        spi_write(addr, 32'hFFFFFFFF);
        spi_read(addr, received);

        if (received !== expected)
            $fatal(1,
                "ERRO %s: esperado=%08h recebido=%08h",
                name, expected, received);

        $display("PASS: %s - somente leitura", name);
    endtask

    // Sequencia de testes
    initial begin
        rst_n = 1'b0;
        spi_sclk = 1'b0;
        spi_cs_n = 1'b1;
        spi_mosi = 1'b0;

        // Status simulados do AES
        aes_busy = 1'b0;
        aes_done = 1'b1;
        aes_error = 1'b0;
        blocks_done = 9'h12A;

        // pll_locked e controlado pelo modulo PLL
        #5 rst_n = 1'b1;

        // TESTE 1: KEY0 a KEY3
        check_rw(6'h00, 32'h00010203, "KEY0");
        check_rw(6'h01, 32'h04050607, "KEY1");
        check_rw(6'h02, 32'h08090A0B, "KEY2");
        check_rw(6'h03, 32'h0C0D0E0F, "KEY3");

        if (cfg_key !==
            128'h000102030405060708090A0B0C0D0E0F)
            $fatal(1, "ERRO: chave de 128 bits");

        $display("PASS: Chave AES-128 completa");

        // TESTE 2: IV0 a IV3
        check_rw(6'h04, 32'h10111213, "IV0");
        check_rw(6'h05, 32'h14151617, "IV1");
        check_rw(6'h06, 32'h18191A1B, "IV2");
        check_rw(6'h07, 32'h1C1D1E1F, "IV3");

        if (cfg_iv !==
            128'h101112131415161718191A1B1C1D1E1F)
            $fatal(1, "ERRO: IV de 128 bits");

        $display("PASS: IV completo");

        // TESTE 3: COUNTER
        check_rw(6'h08, 32'h11223344, "COUNTER_HI");
        check_rw(6'h09, 32'h55667788, "COUNTER_LO");

        if (cfg_counter !== 64'h1122334455667788)
            $fatal(1, "ERRO: COUNTER de 64 bits");

        $display("PASS: COUNTER completo");

        // TESTE 4: NUM_BLOCKS
        check_rw(6'h0A, 32'd256, "NUM_BLOCKS");

        // TESTE 5: AES_CONTROL
        // MODE=101, DECRYPT=1, START=0
        check_rw(6'h0B, 32'h00000016, "AES_CONTROL");

        // START=1 deve gerar apenas um pulso
        spi_write(6'h0B, 32'h00000017);

        if (start_count != 1)
            $fatal(1, "ERRO: pulso START");

        if (aes_start !== 1'b0)
            $fatal(1, "ERRO: START permaneceu ativo");

        begin
            logic [31:0] received;

            spi_read(6'h0B, received);

            if (received !== 32'h00000016)
                $fatal(1, "ERRO: leitura AES_CONTROL");
        end

        if (start_count != 1)
            $fatal(1, "ERRO: START repetido");

        $display("PASS: Pulso START");

        // TESTE 6: AES_STATUS
        check_ro(6'h0C, 32'h00000952, "AES_STATUS");

        // TESTE 7: VERSION
        check_ro(6'h0D, 32'h00010000, "VERSION");

        // TESTE 8: PLL inicialmente desabilitado
        if (pll_locked !== 1'b0 ||
            sys_clk !== 1'b0)
            $fatal(1, "ERRO: PLL deveria iniciar desligado");

        check_ro(6'h0F, 32'h00000000,
                 "SYSTEM_STATUS inicial");

        // TESTE 9: habilitacao do PLL via SPI
        // MEM_SEL_AES=1, PLL_ENABLE=1, DIV_SEL=11
        check_rw(6'h0E, 32'h0000000F,
                 "SYSTEM_CONTROL");

        if (!mem_sel_aes || !pll_enable ||
            pll_div_sel !== 2'b11)
            $fatal(1, "ERRO: configuracao do PLL");

        // Aguarda PLL_LOCKED com timeout
        begin
            integer timeout;
            timeout = 0;

            while (pll_locked !== 1'b1 &&
                   timeout < 100) begin
                @(posedge clk) timeout++;
            end

            if (pll_locked !== 1'b1)
                $fatal(1, "ERRO: PLL nao atingiu LOCK");
        end

        $display("PASS: PLL habilitado pelo SPI");

        // Consulta PLL_LOCKED pelo SPI
        check_ro(6'h0F, 32'h00000001,
                 "SYSTEM_STATUS com LOCK");

        // TESTE 10: desabilita PLL pelo SPI
        spi_write(6'h0E, 32'h00000000);

        if (pll_locked !== 1'b0 ||
            sys_clk !== 1'b0)
            $fatal(1, "ERRO: PLL nao desligou");

        check_ro(6'h0F, 32'h00000000,
                 "SYSTEM_STATUS apos desligamento");

        $display("PASS: Integracao SPI + PLL");

        $display("-----------------------------------");
        $display("PASS: Todos os testes SPI e PLL");
        $display("-----------------------------------");

        $finish;
    end

endmodule
