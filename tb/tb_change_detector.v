`timescale 1ns/1ps
module tb_change_detector;
    localparam W = 64, H = 16, NB = 16;
    reg clk = 0, rst_n = 0, frame_start = 0, valid_in = 0;
    reg [7:0] pixel = 0;
    reg [13:0] threshold = 500;
    wire block_valid, block_changed, frame_changed;
    wire [3:0] block_id;
    reg [7:0] img [0:W*H-1];
    integer now [0:NB-1], old [0:NB-1];
    integer f, n, b, d, errors = 0, seen;
    reg any;

    change_detector #(.IMG_W(W), .IMG_H(H)) dut (.clk(clk), .rst_n(rst_n),
        .frame_start(frame_start), .valid_in(valid_in), .pixel(pixel),
        .threshold(threshold), .block_valid(block_valid),
        .block_changed(block_changed), .block_id(block_id),
        .frame_changed(frame_changed));

    always #5 clk = ~clk;

    always @(negedge clk) if (block_valid) begin
        b = block_id;
        d = now[b] - old[b]; if (d < 0) d = -d;
        if (block_changed !== (d > threshold) || b != seen) errors = errors + 1;
        seen = seen + 1;
    end

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (n = 0; n < W*H; n = n + 1) img[n] = 100;
        // 0: prime, 1: same, 2: bright patch, 3: same, 4-9: random patches
        for (f = 0; f < 10; f = f + 1) begin
            if (f == 2)
                for (n = 0; n < 8; n = n + 1) img[2*W + 16 + n] = 250;
            if (f >= 4)
                for (n = 0; n < 200; n = n + 1) img[$urandom % (W*H)] = $urandom;
            for (b = 0; b < NB; b = b + 1) begin old[b] = now[b]; now[b] = 0; end
            any = 0; seen = 0;
            for (n = 0; n < W*H; n = n + 1) begin
                b = (n / W / 8) * 8 + (n % W) / 8;
                now[b] = now[b] + img[n];
            end
            for (b = 0; b < NB; b = b + 1) begin
                d = now[b] - old[b]; if (d < 0) d = -d;
                if (f > 0 && d > threshold) any = 1;
            end
            @(negedge clk); frame_start = 1; valid_in = 0;
            @(negedge clk); frame_start = 0;
            for (n = 0; n < W*H; n = n + 1) begin
                while ($urandom % 4 == 0) begin valid_in = 0; @(negedge clk); end
                valid_in = 1; pixel = img[n];
                @(negedge clk);
            end
            valid_in = 0;
            repeat (3) @(negedge clk);
            if (frame_changed !== any || seen != (f == 0 ? 0 : NB)) errors = errors + 1;
            $display("frame %0d: changed=%b", f, frame_changed);
        end
        if (errors == 0) $display("PASS");
        else $display("%0d errors", errors);
        $finish;
    end
endmodule
