// UART transmitter, 8N1. Baud rate = clk / CLKS_PER_BIT.
module uart_tx #(parameter CLKS_PER_BIT = 434) (   // 50 MHz / 115200
    input            clk,
    input            rst_n,
    input            tx_start,   // pulse for one clock to send tx_data
    input      [7:0] tx_data,
    output reg       tx,         // serial line, idles high
    output reg       tx_busy,
    output reg       tx_done     // one-clock pulse at end of stop bit
);
    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  data_r;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; tx <= 1'b1; tx_busy <= 1'b0; tx_done <= 1'b0;
            clk_cnt <= 0; bit_idx <= 0; data_r <= 8'h00;
        end else begin
            tx_done <= 1'b0;
            case (state)
                IDLE: begin
                    tx <= 1'b1; clk_cnt <= 0; bit_idx <= 0;
                    if (tx_start) begin
                        data_r <= tx_data; tx_busy <= 1'b1; state <= START;
                    end
                end
                START: begin
                    tx <= 1'b0;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin clk_cnt <= 0; state <= DATA; end
                    else clk_cnt <= clk_cnt + 1;
                end
                DATA: begin
                    tx <= data_r[bit_idx];               // LSB first
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0;
                        if (bit_idx == 3'd7) begin bit_idx <= 0; state <= STOP; end
                        else bit_idx <= bit_idx + 1;
                    end else clk_cnt <= clk_cnt + 1;
                end
                STOP: begin
                    tx <= 1'b1;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0; tx_done <= 1'b1; tx_busy <= 1'b0; state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1;
                end
            endcase
        end
    end
endmodule
