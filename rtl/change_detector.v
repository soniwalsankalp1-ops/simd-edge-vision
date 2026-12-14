`include "vision_params.vh"

// Sums each BLOCK x BLOCK tile and compares it with the same tile of the
// previous frame. IMG_W and IMG_H must be multiples of BLOCK.
module change_detector #(
    parameter PIXEL_W = `PIXEL_W,
    parameter IMG_W   = `IMG_W,
    parameter IMG_H   = `IMG_H,
    parameter BLOCK   = `BLOCK,
    parameter SUM_W   = PIXEL_W + 2*$clog2(BLOCK),
    parameter NBLK    = (IMG_W/BLOCK) * (IMG_H/BLOCK)
) (
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire                    frame_start,
    input  wire                    valid_in,
    input  wire [PIXEL_W-1:0]      pixel,
    input  wire [SUM_W-1:0]        threshold,
    output reg                     block_valid,    // pulse per compared block
    output reg                     block_changed,
    output reg  [$clog2(NBLK)-1:0] block_id,
    output reg                     frame_changed   // sticky until next frame
);
    localparam BX = IMG_W / BLOCK;
    localparam LB = $clog2(BLOCK);
    localparam BXW = $clog2(BX);          // IMG_W/BLOCK: power of 2, >= 2
    localparam BYW = $clog2(IMG_H/BLOCK); // IMG_H/BLOCK: power of 2, >= 2
    localparam integer LAST_X = IMG_W-1;
    localparam integer LAST_Y = IMG_H-1;

    reg [SUM_W-1:0] cur  [0:BX-1];     // sums for the current row of blocks
    reg [SUM_W-1:0] prev [0:NBLK-1];   // previous frame, one total per block
    reg [$clog2(IMG_W)-1:0] x;
    reg [$clog2(IMG_H)-1:0] y;
    reg primed;                        // a full frame has been stored

    wire [BXW-1:0] bx = x[LB +: BXW];
    wire [$clog2(NBLK)-1:0] id = {y[LB +: BYW], bx};
    wire first = (x[LB-1:0] == 0) && (y[LB-1:0] == 0);
    wire last  = (&x[LB-1:0]) && (&y[LB-1:0]);
    wire [SUM_W-1:0] sum  = (first ? {SUM_W{1'b0}} : cur[bx]) + {{(SUM_W-PIXEL_W){1'b0}}, pixel};
    wire [SUM_W-1:0] diff = (sum > prev[id]) ? sum - prev[id] : prev[id] - sum;
    wire changed = diff > threshold;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x <= 0; y <= 0; primed <= 0;
            block_valid <= 0; block_changed <= 0; block_id <= 0; frame_changed <= 0;
        end else if (frame_start) begin
            x <= 0; y <= 0; block_valid <= 0; frame_changed <= 0;
        end else begin
            block_valid <= valid_in && last && primed;
            if (valid_in) begin
                if (last && primed) begin
                    block_changed <= changed;
                    block_id <= id;
                    if (changed) frame_changed <= 1;
                end
                if (x == LAST_X[$clog2(IMG_W)-1:0]) begin
                    x <= 0;
                    if (y == LAST_Y[$clog2(IMG_H)-1:0]) begin y <= 0; primed <= 1; end
                    else y <= y + 1;
                end else
                    x <= x + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (valid_in && !frame_start) begin
            cur[bx] <= sum;
            if (last) prev[id] <= sum;
        end
    end
endmodule
