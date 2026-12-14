`timescale 1ns/1ps
module tb_vision_top;
    localparam W = 64, H = 64;
    reg clk = 0, rst_n = 0, frame_start = 0, in_valid = 0;
    reg [7:0] in_pixel = 0;
    reg [71:0] coeffs;
    reg [13:0] threshold = 500;
    wire in_ready, out_valid, block_valid, block_changed, frame_changed;
    wire [3:0] out_mask;
    wire [79:0] out_accs;
    wire [5:0] block_id;
    reg [7:0] img [0:W*H-1];
    integer f, n, i, t, ox, oy, expv, got, blocks, errors = 0;

    vision_top #(.IMG_W(W), .IMG_H(H)) dut (.clk(clk), .rst_n(rst_n), .frame_start(frame_start),
        .in_valid(in_valid), .in_ready(in_ready), .in_pixel(in_pixel),
        .coeffs(coeffs), .threshold(threshold), .out_valid(out_valid),
        .out_mask(out_mask), .out_accs(out_accs), .block_valid(block_valid),
        .block_changed(block_changed), .block_id(block_id),
        .frame_changed(frame_changed));

    always #5 clk = ~clk;

    always @(negedge clk) begin
        if (out_valid)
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
        if (block_valid) begin
            // only frame 2 differs, and only in block 10
            if (block_changed !== (f >= 2 && f <= 2 && block_id == 10))
                errors = errors + 1;
            blocks = blocks + 1;
        end
    end

    initial begin
        coeffs = {-8'sd1,-8'sd1,-8'sd1,-8'sd1,8'sd8,-8'sd1,-8'sd1,-8'sd1,-8'sd1};
        for (n = 0; n < W*H; n = n + 1) img[n] = $urandom % 200;
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (f = 0; f < 3; f = f + 1) begin
            if (f == 2)   // brighten block 10 (row 1, column 2)
                for (n = 0; n < 64; n = n + 1)
                    img[(8 + n/8)*W + 16 + n%8] = 255;
            ox = 1; oy = 1; got = 0; blocks = 0;
            @(negedge clk); frame_start = 1;
            @(negedge clk); frame_start = 0;
            n = 0;
            while (n < W*H) begin
                @(negedge clk);
                in_valid = ($urandom % 4 != 0);
                in_pixel = img[n];
                #1;
                if (in_valid && in_ready) n = n + 1;
            end
            @(negedge clk); in_valid = 0;
            repeat (30) @(negedge clk);
            if (got != 62*62 || blocks != (f == 0 ? 0 : 64) ||
                frame_changed !== (f == 2)) errors = errors + 1;
            $display("frame %0d: %0d outputs, changed=%b", f, got, frame_changed);
        end
        if (errors == 0) $display("PASS");
        else $display("%0d errors", errors);
        $finish;
    end
    initial begin #5000000 $display("TIMEOUT"); $finish; end
endmodule
