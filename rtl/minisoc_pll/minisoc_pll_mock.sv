
module minisoc_pll_mock (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       enable_i,
    input  logic [1:0] div_sel_i,

    output logic       sys_clk_o,
    output logic       locked_o
);

    logic [7:0] lfsr_r;
    logic [4:0] lock_count_r;
    logic [4:0] lock_target_r;
    logic [2:0] div_count_r;

    logic enable_prev_r;
    logic locked_r;
    logic selected_clk;

    // Controle de habilitacao, aquisicao e divisao
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lfsr_r        <= 8'hA5;
            lock_count_r  <= 5'd0;
            lock_target_r <= 5'd0;
            div_count_r   <= 3'd0;
            enable_prev_r <= 1'b0;
            locked_r      <= 1'b0;
        end
        else begin
            // Sequencia pseudoaleatoria deterministica
            lfsr_r <= {
                lfsr_r[6:0],
                lfsr_r[7] ^ lfsr_r[5] ^
                lfsr_r[4] ^ lfsr_r[3]
            };

            enable_prev_r <= enable_i;

            if (!enable_i) begin
                locked_r     <= 1'b0;
                lock_count_r <= 5'd0;
                div_count_r  <= 3'd0;
            end
            else if (!enable_prev_r) begin
                // Inicio de uma nova aquisicao
                locked_r      <= 1'b0;
                lock_count_r  <= 5'd0;
                lock_target_r <= 5'd4 + {1'b0, lfsr_r[3:0]};
                div_count_r   <= 3'd0;
            end
            else if (!locked_r) begin
                if (lock_count_r == lock_target_r - 5'd1) begin
                    locked_r   <= 1'b1;
                    div_count_r <= 3'd0;
                end
                else begin
                    lock_count_r <= lock_count_r + 5'd1;
                end
            end
            else begin
                div_count_r <= div_count_r + 3'd1;
            end
        end
    end

    // Selecao da frequencia
    always_comb begin
        case (div_sel_i)
            2'b00: selected_clk = clk;
            2'b01: selected_clk = div_count_r[0];
            2'b10: selected_clk = div_count_r[1];
            2'b11: selected_clk = div_count_r[2];
            default: selected_clk = 1'b0;
        endcase
    end

    // Clock liberado somente apos o lock
    assign locked_o = enable_i && locked_r;
    assign sys_clk_o = locked_o && selected_clk;

endmodule
