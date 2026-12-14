`timescale 1ns/1ps
module tb_vision_chip;
    localparam W = 32, H = 32;
    reg clk = 0, rst_n = 0, cfg_we = 0, frame_start = 0, in_valid = 0;
    reg [3:0] cfg_addr = 0;
    reg [7:0] cfg_data = 0, in_pixel = 0;
    wire in_ready, res_valid, block_valid, block_changed, frame_changed;
    wire [19:0] res_data;
    wire [3:0] block_id;
    reg [7:0] img [0:W*H-1];
    reg [71:0] k;
    integer f, n, t, ox, oy, expv, got, blocks, errors = 0;

    vision_chip dut (.clk(clk), .rst_n(rst_n), .cfg_we(cfg_we),
        .cfg_addr(cfg_addr), .cfg_data(cfg_data), .frame_start(frame_start),
        .in_valid(in_valid), .in_ready(in_ready), .in_pixel(in_pixel),
        .res_valid(res_valid), .res_data(res_data), .block_valid(block_valid),
        .block_changed(block_changed), .block_id(block_id),
        .frame_changed(frame_changed));

    always #5 clk = ~clk;

    always @(negedge clk) begin
        if (res_valid) begin
            expv = 0;
            for (t = 0; t < 9; t = t + 1)
                expv = expv + $signed(k[t*8 +: 8]) *
                       $signed({1'b0, img[(oy + t/3 - 1)*W + ox + t%3 - 1]});
            if ($signed(res_data) !== expv) errors = errors + 1;
            got = got + 1;
            if (ox == W-2) begin ox = 1; oy = oy + 1; end
            else ox = ox + 1;
        end
        if (block_valid) begin
            if (block_changed !== (f == 2 && block_id == 6)) errors = errors + 1;
            blocks = blocks + 1;
        end
    end

    task write_cfg(input [3:0] a, input [7:0] d);
        begin
            @(negedge clk); cfg_we = 1; cfg_addr = a; cfg_data = d;
            @(negedge clk); cfg_we = 0;
        end
    endtask

    initial begin
        k = {-8'sd1,-8'sd1,-8'sd1,-8'sd1,8'sd8,-8'sd1,-8'sd1,-8'sd1,-8'sd1};
        for (n = 0; n < W*H; n = n + 1) img[n] = $urandom % 200;
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (n = 0; n < 9; n = n + 1) write_cfg(n, k[n*8 +: 8]);
        write_cfg(9, 500 % 256);
        write_cfg(10, 500 / 256);
        for (f = 0; f < 3; f = f + 1) begin
            if (f == 2)   // brighten block 6 (row 1, column 2)
                for (n = 0; n < 64; n = n + 1) img[(8 + n/8)*W + 16 + n%8] = 255;
            ox = 1; oy = 1; got = 0; blocks = 0;
            @(negedge clk); frame_start = 1;
            @(negedge clk); frame_start = 0;
            n = 0;
            while (n < W*H) begin
                @(negedge clk);
                in_valid = (f == 0) || ($urandom % 4 != 0);
                in_pixel = img[n];
                #1;
                if (in_valid && in_ready) n = n + 1;
            end
            @(negedge clk); in_valid = 0;
            repeat (30) @(negedge clk);
            if (got != 30*30 || blocks != (f == 0 ? 0 : 16) ||
                frame_changed !== (f == 2)) errors = errors + 1;
            $display("frame %0d: %0d results, changed=%b", f, got, frame_changed);
        end
        if (errors == 0) $display("PASS");
        else $display("%0d errors", errors);
        $finish;
    end
    initial begin #2000000 $display("TIMEOUT"); $finish; end
endmodule
