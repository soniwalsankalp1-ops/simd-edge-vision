`include "vision_params.vh"

// Chip top: one pixel stream feeds the filter and the change detector.
// Frames are IMG_W x IMG_H; pulse frame_start before each, while in_ready.
module vision_top #(
    parameter LANES   = `LANES,
    parameter PIXEL_W = `PIXEL_W,
    parameter COEFF_W = `COEFF_W,
    parameter ACC_W   = `ACC_W,
    parameter IMG_W   = `IMG_W,
    parameter IMG_H   = `IMG_H,
    parameter BLOCK   = `BLOCK,
    parameter SUM_W   = PIXEL_W + 2*$clog2(BLOCK),
    parameter NBLK    = (IMG_W/BLOCK) * (IMG_H/BLOCK)
) (
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire                    frame_start,
    input  wire                    in_valid,
    output wire                    in_ready,
    input  wire [PIXEL_W-1:0]      in_pixel,
    input  wire [9*COEFF_W-1:0]    coeffs,
    input  wire [SUM_W-1:0]        threshold,
    output wire                    out_valid,
    output wire [LANES-1:0]        out_mask,
    output wire [LANES*ACC_W-1:0]  out_accs,
    output wire                    block_valid,
    output wire                    block_changed,
    output wire [$clog2(NBLK)-1:0] block_id,
    output wire                    frame_changed
);
    wire accept = in_valid && in_ready;   // count each pixel exactly once

    filter_core #(.LANES(LANES), .PIXEL_W(PIXEL_W), .COEFF_W(COEFF_W),
                  .ACC_W(ACC_W), .IMG_W(IMG_W)) u_filter (
        .clk(clk), .rst_n(rst_n), .frame_start(frame_start),
        .in_valid(in_valid), .in_ready(in_ready), .in_pixel(in_pixel),
        .coeffs(coeffs), .out_valid(out_valid), .out_mask(out_mask),
        .out_accs(out_accs));

    change_detector #(.PIXEL_W(PIXEL_W), .IMG_W(IMG_W), .IMG_H(IMG_H),
                      .BLOCK(BLOCK)) u_change (
        .clk(clk), .rst_n(rst_n), .frame_start(frame_start),
        .valid_in(accept), .pixel(in_pixel), .threshold(threshold),
        .block_valid(block_valid), .block_changed(block_changed),
        .block_id(block_id), .frame_changed(frame_changed));
endmodule
