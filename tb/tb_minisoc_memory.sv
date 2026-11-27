
`timescale 1ns/1ps

module tb_minisoc_memory;

    logic mem_sel_aes;

    logic mem_clk = 0;
    logic [9:0] mem_i_addr;
    logic [31:0] mem_i_data;
    logic mem_i_wr_en;
    logic [31:0] mem_o_data;

    logic aes_clk = 0;
    logic [9:0] aes_addr;
    logic [31:0] aes_wdata;
    logic aes_wr_en;
    logic [31:0] aes_rdata;

    logic [31:0] result;

    minisoc_memory dut (
        .mem_sel_aes(mem_sel_aes),

        .mem_clk(mem_clk),
        .mem_i_addr(mem_i_addr),
        .mem_i_data(mem_i_data),
        .mem_i_wr_en(mem_i_wr_en),
        .mem_o_data(mem_o_data),

        .aes_clk(aes_clk),
        .aes_addr(aes_addr),
        .aes_wdata(aes_wdata),
        .aes_wr_en(aes_wr_en),
        .aes_rdata(aes_rdata)
    );

    // Escrita pela interface externa
    task automatic ext_write(
        input logic [9:0] addr,
        input logic [31:0] data
    );
        mem_i_addr = addr;
        mem_i_data = data;
        mem_i_wr_en = 1'b1;

        #1 mem_clk = 1'b1;
        #1 mem_clk = 1'b0;

        mem_i_wr_en = 1'b0;
    endtask

    // Leitura pela interface externa
    task automatic ext_read(
        input logic [9:0] addr,
        output logic [31:0] data
    );
        mem_i_addr = addr;
        mem_i_wr_en = 1'b0;

        #1 mem_clk = 1'b1;
        #0.1 data = mem_o_data;
        #0.9 mem_clk = 1'b0;
    endtask

    // Escrita pelo AES Engine
    task automatic aes_write(
        input logic [9:0] addr,
        input logic [31:0] data
    );
        aes_addr = addr;
        aes_wdata = data;
        aes_wr_en = 1'b1;

        #1 aes_clk = 1'b1;
        #1 aes_clk = 1'b0;

        aes_wr_en = 1'b0;
    endtask

    // Leitura pelo AES Engine
    task automatic aes_read(
        input logic [9:0] addr,
        output logic [31:0] data
    );
        aes_addr = addr;
        aes_wr_en = 1'b0;

        #1 aes_clk = 1'b1;
        #0.1 data = aes_rdata;
        #0.9 aes_clk = 1'b0;
    endtask

    initial begin
        mem_sel_aes = 1'b0;

        mem_i_addr = '0;
        mem_i_data = '0;
        mem_i_wr_en = 1'b0;

        aes_addr = '0;
        aes_wdata = '0;
        aes_wr_en = 1'b0;

        // TESTE 1: escreve um bloco AES pela interface externa
        ext_write(10'd0, 32'h00112233);
        ext_write(10'd1, 32'h44556677);
        ext_write(10'd2, 32'h8899AABB);
        ext_write(10'd3, 32'hCCDDEEFF);

        ext_read(10'd0, result);
        if (result !== 32'h00112233)
            $fatal(1, "ERRO: word 0");

        ext_read(10'd1, result);
        if (result !== 32'h44556677)
            $fatal(1, "ERRO: word 1");

        ext_read(10'd2, result);
        if (result !== 32'h8899AABB)
            $fatal(1, "ERRO: word 2");

        ext_read(10'd3, result);
        if (result !== 32'hCCDDEEFF)
            $fatal(1, "ERRO: word 3");

        $display("PASS: Escrita e leitura externa");

        // TESTE 2: ultimo endereco da memoria
        ext_write(10'd1023, 32'h12345678);
        ext_read(10'd1023, result);

        if (result !== 32'h12345678)
            $fatal(1, "ERRO: endereco 1023");

        $display("PASS: Capacidade 1024 x 32 bits");

        // TESTE 3: interface AES nao pode escrever
        // enquanto MEMORY DATA for proprietaria
        aes_addr = 10'd0;
        aes_wdata = 32'hFFFFFFFF;
        aes_wr_en = 1'b1;

        #1 aes_clk = 1'b1;
        #1 aes_clk = 1'b0;

        aes_wr_en = 1'b0;

        ext_read(10'd0, result);

        if (result !== 32'h00112233)
            $fatal(1, "ERRO: escrita AES sem ownership");

        $display("PASS: Protecao do acesso externo");

        // TESTE 4: transfere propriedade ao AES
        // Ambos os clocks estao em nivel baixo
        mem_sel_aes = 1'b1;

        aes_read(10'd0, result);

        if (result !== 32'h00112233)
            $fatal(1, "ERRO: leitura pelo AES");

        aes_write(10'd1, 32'hCAFEBABE);
        aes_read(10'd1, result);

        if (result !== 32'hCAFEBABE)
            $fatal(1, "ERRO: escrita pelo AES");

        $display("PASS: Acesso pelo AES Engine");

        // TESTE 5: interface externa nao pode escrever
        // enquanto AES for proprietario
        mem_i_addr = 10'd1;
        mem_i_data = 32'hDEADBEEF;
        mem_i_wr_en = 1'b1;

        #1 mem_clk = 1'b1;
        #1 mem_clk = 1'b0;

        mem_i_wr_en = 1'b0;

        aes_read(10'd1, result);

        if (result !== 32'hCAFEBABE)
            $fatal(1, "ERRO: escrita externa sem ownership");

        $display("PASS: Protecao do acesso AES");

        // TESTE 6: devolve propriedade ao externo
        mem_sel_aes = 1'b0;

        ext_read(10'd1, result);

        if (result !== 32'hCAFEBABE)
            $fatal(1, "ERRO: retorno do ownership");

        $display("PASS: Retorno para MEMORY DATA");

        $display("--------------------------------");
        $display("PASS: Todos os testes da memoria");
        $display("--------------------------------");

        $finish;
    end

endmodule
