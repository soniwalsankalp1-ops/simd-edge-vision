`timescale 1ns/1ps
module tb_filter_core;
    localparam W = 64, H = 8;
    reg clk = 0, rst_n = 0, frame_start = 0, in_valid = 0;
    reg [7:0] in_pixel = 0;
    reg [71:0] coeffs = 0;
    wire in_ready, out_valid;
    wire [3:0] out_mask;
    wire [79:0] out_accs;
    reg [7:0] img [0:W*H-1];
    integer f, n, i, t, ox, oy, expv, errors = 0, got = 0, cycles = 0;

    filter_core #(.IMG_W(64)) dut (.clk(clk), .rst_n(rst_n), .frame_start(frame_start),
        .in_valid(in_valid), .in_ready(in_ready), .in_pixel(in_pixel),
        .coeffs(coeffs), .out_valid(out_valid), .out_mask(out_mask),
        .out_accs(out_accs));

    always #5 clk = ~clk;
    always @(posedge clk) cycles = cycles + 1;

    // Check results in raster order
    always @(negedge clk) if (out_valid) begin
        for (i = 0; i < 4; i = i + 1) if (out_mask[i]) begin
            expv = 0;
            for (t = 0; t < 9; t = t + 1)
                expv = expv + $signed(coeffs[t*8 +: 8]) *
                       $signed({1'b0, img[(oy + t/3 - 1)*W + ox + t%3 - 1]});
            if ($signed(out_accs[i*20 +: 20]) !== expv) errors = errors + 1;
            got = got + 1;
            if (ox == W-2) begin ox = 1; oy = oy + 1; end
            else ox = ox + 1;
        end
    end

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (f = 0; f < 4; f = f + 1) begin
            if (f == 0)      // edge detect
                coeffs = {-8'sd1,-8'sd1,-8'sd1,-8'sd1,8'sd8,-8'sd1,-8'sd1,-8'sd1,-8'sd1};
            else if (f == 1) // blur
                coeffs = {8'sd1,8'sd2,8'sd1,8'sd2,8'sd4,8'sd2,8'sd1,8'sd2,8'sd1};
            else
                coeffs = {$urandom, $urandom, $urandom};
            for (n = 0; n < W*H; n = n + 1) img[n] = $urandom;
            ox = 1; oy = 1; got = 0;
            @(negedge clk); frame_start = 1;
            @(negedge clk); frame_start = 0; cycles = 0;
            n = 0;
            while (n < W*H) begin
                @(negedge clk);
                in_valid = (f < 2) || ($urandom % 4 != 0);
                in_pixel = img[n];
                #1;
                if (in_valid && in_ready) n = n + 1;
            end
            @(negedge clk); in_valid = 0;
            repeat (30) @(negedge clk);
            if (got != (W-2)*(H-2)) errors = errors + 1;
            $display("frame %0d: %0d outputs, %0d clocks", f, got, cycles - 30);
        end
        if (errors == 0) $display("PASS");
        else $display("%0d errors", errors);
        $finish;
    end
    initial begin #2000000 $display("TIMEOUT"); $finish; end
endmodule
