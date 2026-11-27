
module minisoc_memory (
    input  logic        mem_sel_aes,

    // Interface externa MEMORY DATA
    input  logic        mem_clk,
    input  logic [9:0]  mem_i_addr,
    input  logic [31:0] mem_i_data,
    input  logic        mem_i_wr_en,
    output logic [31:0] mem_o_data,

    // Interface do AES Engine
    input  logic        aes_clk,
    input  logic [9:0]  aes_addr,
    input  logic [31:0] aes_wdata,
    input  logic        aes_wr_en,
    output logic [31:0] aes_rdata
);

    // Memoria fisica: 1024 palavras de 32 bits
    logic [31:0] memory [0:1023];

    logic        selected_clk;
    logic [9:0]  selected_addr;
    logic [31:0] selected_wdata;
    logic        selected_wr_en;
    logic [31:0] read_data;

    // Seleciona o mestre proprietario da memoria
    assign selected_clk = mem_sel_aes ? aes_clk : mem_clk;

    assign selected_addr =
        mem_sel_aes ? aes_addr : mem_i_addr;

    assign selected_wdata =
        mem_sel_aes ? aes_wdata : mem_i_data;

    assign selected_wr_en =
        mem_sel_aes ? aes_wr_en : mem_i_wr_en;

    // Porta unica com leitura e escrita sincronas
    always_ff @(posedge selected_clk) begin
        if (selected_wr_en)
            memory[selected_addr] <= selected_wdata;
        else
            read_data <= memory[selected_addr];
    end

    // Dados direcionados ao mestre selecionado
    assign mem_o_data =
        mem_sel_aes ? 32'b0 : read_data;

    assign aes_rdata =
        mem_sel_aes ? read_data : 32'b0;

endmodule
