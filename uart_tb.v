`timescale 1ns/1ps
// Self-checking loopback testbench: uart_tx -> uart_rx.
module uart_tb;
    localparam CLKS_PER_BIT = 16;          // small value keeps simulation fast
    localparam CLK_PERIOD   = 10;          // 100 MHz

    reg        clk = 0, rst_n = 0;
    reg        tx_start = 0;
    reg  [7:0] tx_data  = 0;
    wire       tx_line, tx_busy, tx_done;
    wire [7:0] rx_data;
    wire       rx_valid, frame_err;

    reg  force_en = 0, force_val = 1;      // lets the testbench drive a bad frame
    wire rx_line = force_en ? force_val : tx_line;

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .rst_n(rst_n), .tx_start(tx_start), .tx_data(tx_data),
        .tx(tx_line), .tx_busy(tx_busy), .tx_done(tx_done));

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx_in(rx_line),
        .rx_data(rx_data), .rx_valid(rx_valid), .frame_err(frame_err));

    always #(CLK_PERIOD/2) clk = ~clk;

    integer errors = 0;

    task send_and_check(input [7:0] b);
        begin
            @(posedge clk); tx_data <= b; tx_start <= 1'b1;
            @(posedge clk); tx_start <= 1'b0;
            wait (rx_valid);
            if (rx_data !== b || frame_err) begin
                errors = errors + 1;
                $display("FAIL  sent=%02h got=%02h frame_err=%b", b, rx_data, frame_err);
            end else $display("PASS  sent=%02h got=%02h", b, rx_data);
            wait (tx_done);
            @(posedge clk);
        end
    endtask

    task bit_time; repeat (CLKS_PER_BIT) @(posedge clk); endtask

    // Bit-bang a frame whose stop bit is 0 and expect frame_err.
    task send_bad_stop(input [7:0] b);
        integer i;
        begin
            force_en = 1;
            force_val = 0; bit_time;                       // start
            for (i = 0; i < 8; i = i + 1) begin force_val = b[i]; bit_time; end
            force_val = 0; bit_time;                       // bad stop bit
            force_val = 1; force_en = 0;                   // release line
            if (!rx_valid) wait (rx_valid);
            if (!frame_err) begin errors = errors + 1; $display("FAIL  frame error not flagged"); end
            else $display("PASS  frame error flagged for %02h", b);
            repeat (4 * CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    task send_glitch;                                      // too short to be a start bit
        begin
            force_en = 1; force_val = 0;
            repeat (CLKS_PER_BIT / 4) @(posedge clk);
            force_val = 1; force_en = 0;
            repeat (3 * CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    initial begin
        $dumpfile("uart.vcd");
        $dumpvars(0, uart_tb);
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);

        send_and_check(8'h55);     // alternating bits
        send_and_check(8'hA3);
        send_and_check(8'h00);     // all zeros
        send_and_check(8'hFF);     // all ones
        send_and_check(8'h01);     // only LSB set
        send_and_check(8'h80);     // only MSB set
        send_and_check(8'h41);     // 'A', back-to-back with the previous frame

        send_bad_stop(8'h3C);      // framing error
        send_and_check(8'h5A);     // receiver recovers afterwards

        send_glitch;               // must not produce a frame
        if (rx_valid) begin errors = errors + 1; $display("FAIL  glitch accepted"); end
        send_and_check(8'hC3);

        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d TEST(S) FAILED", errors);
        $finish;
    end

    initial begin
        #2_000_000;
        $display("TIMEOUT");
        $finish;
    end
endmodule
