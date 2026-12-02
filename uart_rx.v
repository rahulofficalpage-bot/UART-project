// UART receiver, 8N1. Samples each bit at its midpoint.
module uart_rx #(parameter CLKS_PER_BIT = 434) (
    input            clk,
    input            rst_n,
    input            rx_in,
    output reg [7:0] rx_data,
    output reg       rx_valid,    // one-clock pulse when a frame has been received
    output reg       frame_err    // stop bit was 0 (valid together with rx_valid)
);
    localparam IDLE = 3'd0, START = 3'd1, DATA = 3'd2, STOP = 3'd3, WAIT_IDLE = 3'd4;

    reg        rx_m, rx;          // two-flop synchronizer
    reg [2:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_m <= 1'b1; rx <= 1'b1; state <= IDLE; clk_cnt <= 0; bit_idx <= 0;
            rx_data <= 8'h00; rx_valid <= 1'b0; frame_err <= 1'b0;
        end else begin
            rx_m <= rx_in; rx <= rx_m;
            rx_valid <= 1'b0;
            case (state)
                IDLE: begin
                    clk_cnt <= 0; bit_idx <= 0;
                    if (rx == 1'b0) state <= START;       // falling edge
                end
                START: begin                               // confirm start bit at its midpoint
                    if (clk_cnt == (CLKS_PER_BIT - 1) / 2) begin
                        clk_cnt <= 0;
                        state   <= (rx == 1'b0) ? DATA : IDLE;   // glitch rejected
                    end else clk_cnt <= clk_cnt + 1;
                end
                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 0;
                        rx_data[bit_idx] <= rx;
                        if (bit_idx == 3'd7) begin bit_idx <= 0; state <= STOP; end
                        else bit_idx <= bit_idx + 1;
                    end else clk_cnt <= clk_cnt + 1;
                end
                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt   <= 0;
                        frame_err <= (rx == 1'b0);
                        rx_valid  <= 1'b1;
                        state     <= WAIT_IDLE;
                    end else clk_cnt <= clk_cnt + 1;
                end
                WAIT_IDLE: if (rx == 1'b1) state <= IDLE;  // line must return high first
                default:   state <= IDLE;
            endcase
        end
    end
endmodule
