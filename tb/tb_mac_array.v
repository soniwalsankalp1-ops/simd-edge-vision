`timescale 1ns/1ps
module tb_mac_array;
    reg clk = 0, rst_n = 0, clear = 0, valid_in = 0;
    reg [3:0] lane_en = 4'hF;
    reg [31:0] pixels = 0;
    reg signed [7:0] coeff = 0;
    wire [3:0] valid_out, saturated;
    wire [79:0] accs;
    integer model [0:3];
    integer errors = 0, n, i;

    mac_array dut (.clk(clk), .rst_n(rst_n), .lane_en(lane_en), .clear(clear),
        .valid_in(valid_in), .pixels(pixels), .coeff(coeff),
        .valid_out(valid_out), .accs(accs), .saturated(saturated));

    always #5 clk = ~clk;

    initial begin
        for (i = 0; i < 4; i = i + 1) model[i] = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        // 200 filter windows of 9 taps each, random lane masks
        for (n = 0; n < 1800; n = n + 1) begin
            @(negedge clk);
            clear = (n % 9 == 0);
            valid_in = 1;
            if (clear) lane_en = $urandom;
            pixels = $urandom;
            coeff = $urandom;
            for (i = 0; i < 4; i = i + 1)
                if (lane_en[i]) begin
                    if (clear) model[i] = 0;
                    model[i] = model[i] + $signed({1'b0, pixels[i*8 +: 8]}) * coeff;
                end
            @(posedge clk); #1;
            for (i = 0; i < 4; i = i + 1)
                if ($signed(accs[i*20 +: 20]) !== model[i] ||
                    valid_out[i] !== lane_en[i] || saturated[i] !== 1'b0)
                    errors = errors + 1;
        end
        if (errors == 0) $display("PASS");
        else $display("%0d errors", errors);
        $finish;
    end
endmodule
