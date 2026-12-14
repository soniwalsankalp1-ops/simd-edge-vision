`include "vision_params.vh"

// Takes pixels in raster order and outputs a 3-pixel vertical column:
// top (2 rows ago), mid (previous row), bot (current row).
// Storage is flip-flops here; swap for SRAM in a later version.
module line_buffer #(
    parameter PIXEL_W = `PIXEL_W,
    parameter IMG_W   = `IMG_W
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               frame_start,  // pulse before a new frame
    input  wire               valid_in,
    input  wire [PIXEL_W-1:0] pixel_in,
    output reg                valid_out,    // high once two rows are stored
    output reg  [PIXEL_W-1:0] top,
    output reg  [PIXEL_W-1:0] mid,
    output reg  [PIXEL_W-1:0] bot
);
    reg [PIXEL_W-1:0] row1 [0:IMG_W-1];   // previous row
    reg [PIXEL_W-1:0] row2 [0:IMG_W-1];   // row before that
    reg [$clog2(IMG_W)-1:0] col;
    localparam integer LAST_X = IMG_W-1;
    reg [1:0] rows_done;                  // counts 0, 1, 2

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col <= 0; rows_done <= 0; valid_out <= 0;
        end else if (frame_start) begin
            col <= 0; rows_done <= 0; valid_out <= 0;
        end else begin
            valid_out <= valid_in && rows_done == 2;
            if (valid_in) begin
                if (col == LAST_X[$clog2(IMG_W)-1:0]) begin
                    col <= 0;
                    if (rows_done != 2) rows_done <= rows_done + 1;
                end else
                    col <= col + 1;
            end
        end
    end

    // Data registers need no reset (saves area)
    always @(posedge clk) begin
        if (valid_in && !frame_start) begin
            top <= row2[col];
            mid <= row1[col];
            bot <= pixel_in;
            row2[col] <= row1[col];
            row1[col] <= pixel_in;
        end
    end
endmodule
