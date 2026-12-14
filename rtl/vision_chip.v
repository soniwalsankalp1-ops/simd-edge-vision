`include "vision_params.vh"

// Pin-reduced wrapper around vision_top.
// Config writes (before a frame): addr 0-8 = coefficients, row-major,
// addr 9 = threshold[7:0], addr 10 = threshold[13:8].
// Results leave one per clock on res_data while res_valid is high.
// Input is paused while results are sent, so the lane registers hold them.
module vision_chip #(
    parameter LANES = `LANES,
    parameter ACC_W = `ACC_W,
    parameter IMG_W = `IMG_W,
    parameter IMG_H = `IMG_H,
    parameter NBLK  = (IMG_W/`BLOCK) * (IMG_H/`BLOCK)
) (
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire                    cfg_we,
    input  wire [3:0]              cfg_addr,
    input  wire [7:0]              cfg_data,
    input  wire                    frame_start,
    input  wire                    in_valid,
    output wire                    in_ready,
    input  wire [7:0]              in_pixel,
    output wire                    res_valid,
    output wire [ACC_W-1:0]        res_data,
    output wire                    block_valid,
    output wire                    block_changed,
    output wire [$clog2(NBLK)-1:0] block_id,
    output wire                    frame_changed
);
    reg [71:0] coeffs;
    reg [13:0] threshold;
    integer i;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            coeffs <= 0; threshold <= 0;
        end else if (cfg_we) begin
            for (i = 0; i < 9; i = i + 1)
                if (cfg_addr == i[3:0]) coeffs[i*8 +: 8] <= cfg_data;
            if (cfg_addr == 9)  threshold[7:0]  <= cfg_data;
            if (cfg_addr == 10) threshold[13:8] <= cfg_data[5:0];
        end
    end

    wire core_ready, out_valid;
    wire [LANES-1:0] out_mask;
    wire [LANES*ACC_W-1:0] out_accs;
    localparam integer LAST_IDX = LANES-1;
    reg sending;
    reg [$clog2(LANES)-1:0] idx;

    assign in_ready  = core_ready && !sending;
    assign res_valid = sending && out_mask[idx];
    assign res_data  = out_accs[idx*ACC_W +: ACC_W];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sending <= 0; idx <= 0;
        end else if (out_valid) begin
            sending <= 1; idx <= 0;
        end else if (sending) begin
            if (idx == LAST_IDX[$clog2(LANES)-1:0]) sending <= 0;
            idx <= idx + 1;
        end
    end

    vision_top #(.LANES(LANES), .ACC_W(ACC_W), .IMG_W(IMG_W), .IMG_H(IMG_H)) u_top (
        .clk(clk), .rst_n(rst_n), .frame_start(frame_start),
        .in_valid(in_valid && !sending), .in_ready(core_ready),
        .in_pixel(in_pixel), .coeffs(coeffs), .threshold(threshold),
        .out_valid(out_valid), .out_mask(out_mask), .out_accs(out_accs),
        .block_valid(block_valid), .block_changed(block_changed),
        .block_id(block_id), .frame_changed(frame_changed));
endmodule
