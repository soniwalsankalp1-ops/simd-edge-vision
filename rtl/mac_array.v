`include "vision_params.vh"

// LANES copies of mac_lane. Control and coefficient are shared (SIMD);
// each lane gets its own pixel. Lane i uses bits [i*W +: W].
module mac_array #(
    parameter LANES   = `LANES,
    parameter PIXEL_W = `PIXEL_W,
    parameter COEFF_W = `COEFF_W,
    parameter ACC_W   = `ACC_W
) (
    input  wire                      clk,
    input  wire                      rst_n,
    input  wire [LANES-1:0]          lane_en,
    input  wire                      clear,
    input  wire                      valid_in,
    input  wire [LANES*PIXEL_W-1:0]  pixels,
    input  wire signed [COEFF_W-1:0] coeff,
    output wire [LANES-1:0]          valid_out,
    output wire [LANES*ACC_W-1:0]    accs,
    output wire [LANES-1:0]          saturated
);
    genvar i;
    generate
        for (i = 0; i < LANES; i = i + 1) begin : g_lane
            mac_lane #(.PIXEL_W(PIXEL_W), .COEFF_W(COEFF_W), .ACC_W(ACC_W)) u_lane (
                .clk(clk), .rst_n(rst_n), .en(lane_en[i]), .clear(clear),
                .valid_in(valid_in), .pixel(pixels[i*PIXEL_W +: PIXEL_W]),
                .coeff(coeff), .valid_out(valid_out[i]),
                .acc(accs[i*ACC_W +: ACC_W]), .saturated(saturated[i]));
        end
    endgenerate
endmodule
