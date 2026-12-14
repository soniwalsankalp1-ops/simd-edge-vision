`include "vision_params.vh"

// One SIMD lane: acc = acc + pixel * coeff, saturating.
// clear + valid_in starts a new sum with the current product.
module mac_lane #(
    parameter PIXEL_W = `PIXEL_W,
    parameter COEFF_W = `COEFF_W,
    parameter ACC_W   = `ACC_W      // must be >= PIXEL_W + COEFF_W + 1
) (
    input  wire                      clk,
    input  wire                      rst_n,
    input  wire                      en,        // lane enable
    input  wire                      clear,
    input  wire                      valid_in,
    input  wire        [PIXEL_W-1:0] pixel,
    input  wire signed [COEFF_W-1:0] coeff,
    output reg                       valid_out,
    output reg  signed [ACC_W-1:0]   acc,
    output reg                       saturated  // sticky until clear
);
    localparam signed [ACC_W-1:0] ACC_MAX = {1'b0, {(ACC_W-1){1'b1}}};
    localparam signed [ACC_W-1:0] ACC_MIN = {1'b1, {(ACC_W-1){1'b0}}};

    wire signed [PIXEL_W+COEFF_W:0] product = $signed({1'b0, pixel}) * coeff;
    wire signed [ACC_W-1:0] base = clear ? {ACC_W{1'b0}} : acc;
    wire signed [ACC_W:0]   sum  =          // one guard bit
        $signed({base[ACC_W-1], base}) +
        $signed({{(ACC_W-PIXEL_W-COEFF_W){product[PIXEL_W+COEFF_W]}}, product});
    wire over  = !sum[ACC_W] &&  sum[ACC_W-1];
    wire under =  sum[ACC_W] && !sum[ACC_W-1];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            acc <= 0; valid_out <= 0; saturated <= 0;
        end else begin
            valid_out <= en && valid_in;
            if (en && valid_in) begin
                acc       <= over ? ACC_MAX : under ? ACC_MIN : sum[ACC_W-1:0];
                saturated <= (over || under) || (saturated && !clear);
            end else if (en && clear) begin
                acc <= 0; saturated <= 0;
            end
        end
    end
endmodule
