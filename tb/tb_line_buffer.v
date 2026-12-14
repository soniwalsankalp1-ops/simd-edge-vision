`timescale 1ns/1ps
module tb_line_buffer;
    reg clk = 0, rst_n = 0, frame_start = 0, valid_in = 0;
    reg [7:0] pixel_in = 0;
    wire valid_out;
    wire [7:0] top, mid, bot;
    reg [7:0] img [0:64*6-1];
    integer f, n, errors = 0, checked = 0;

    line_buffer #(.IMG_W(64)) dut (.clk(clk), .rst_n(rst_n), .frame_start(frame_start),
        .valid_in(valid_in), .pixel_in(pixel_in), .valid_out(valid_out),
        .top(top), .mid(mid), .bot(bot));

    always #5 clk = ~clk;

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (f = 0; f < 3; f = f + 1) begin       // 3 frames of 64 x 6
            @(negedge clk); frame_start = 1; valid_in = 0;
            @(negedge clk); frame_start = 0;
            for (n = 0; n < 64*6; n = n + 1) begin
                while ($urandom % 4 == 0) begin    // random gap
                    valid_in = 0;
                    @(posedge clk); #1;
                    if (valid_out !== 0) errors = errors + 1;
                    @(negedge clk);
                end
                img[n] = $urandom; pixel_in = img[n]; valid_in = 1;
                @(posedge clk); #1;
                if (valid_out !== (n >= 128)) errors = errors + 1;
                if (n >= 128) begin
                    checked = checked + 1;
                    if (top !== img[n-128] || mid !== img[n-64] || bot !== img[n])
                        errors = errors + 1;
                end
                @(negedge clk);
            end
        end
        if (errors == 0 && checked == 768) $display("PASS");
        else $display("%0d errors, %0d checked", errors, checked);
        $finish;
    end
endmodule
