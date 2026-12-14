`include "vision_params.vh"

// Streaming 3x3 filter: line buffer -> window store -> SIMD MAC lanes.
// Input: valid/ready. Output: one-clock out_valid pulse with up to LANES
// results (out_mask marks the used ones). No output back-pressure yet.
// Image borders are skipped. coeffs: tap t at [t*COEFF_W +: COEFF_W],
// row-major from top-left; keep stable during a frame.
module filter_core #(
    parameter LANES   = `LANES,     // IMG_W must be >= LANES + 2
    parameter PIXEL_W = `PIXEL_W,
    parameter COEFF_W = `COEFF_W,
    parameter ACC_W   = `ACC_W,
    parameter IMG_W   = `IMG_W
) (
    input  wire                     clk,
    input  wire                     rst_n,
    input  wire                     frame_start,  // only while in_ready
    input  wire                     in_valid,
    output wire                     in_ready,
    input  wire [PIXEL_W-1:0]       in_pixel,
    input  wire [9*COEFF_W-1:0]     coeffs,
    output wire                     out_valid,
    output wire [LANES-1:0]         out_mask,
    output wire [LANES*ACC_W-1:0]   out_accs
);
    localparam COLS = LANES + 2;
    localparam IXW  = $clog2(COLS);
    localparam integer LAST_X = IMG_W-1;
    localparam LOAD = 2'd0, COMPUTE = 2'd1, DONE = 2'd2;

    reg [1:0] state;
    reg [3:0] tap;
    reg [1:0] trow, tcol;
    reg [$clog2(COLS+1)-1:0] fill;
    reg [$clog2(IMG_W)-1:0]  x;
    reg row_end;
    reg [LANES-1:0] mask;
    reg [PIXEL_W-1:0] w0 [0:COLS-1], w1 [0:COLS-1], w2 [0:COLS-1];

    wire col_valid;
    wire [PIXEL_W-1:0] top, mid, bot;
    wire last_col = (x == LAST_X[$clog2(IMG_W)-1:0]);
    wire group_done = col_valid && (fill == COLS-1 || last_col);

    assign in_ready = (state == LOAD) && !group_done;

    line_buffer #(.PIXEL_W(PIXEL_W), .IMG_W(IMG_W)) u_lb (
        .clk(clk), .rst_n(rst_n), .frame_start(frame_start),
        .valid_in(in_valid && in_ready), .pixel_in(in_pixel),
        .valid_out(col_valid), .top(top), .mid(mid), .bot(bot));

    reg [LANES*PIXEL_W-1:0] lane_pixels;
    integer i, j;
    reg [IXW-1:0] sel;
    always @* begin
        for (i = 0; i < LANES; i = i + 1) begin
            sel = {{(IXW-2){1'b0}}, tcol} + i[IXW-1:0];
            lane_pixels[i*PIXEL_W +: PIXEL_W] =
                (trow == 0) ? w0[sel] : (trow == 1) ? w1[sel] : w2[sel];
        end
    end

    wire computing = (state == COMPUTE);
    wire signed [COEFF_W-1:0] coeff_sel = coeffs[tap*COEFF_W +: COEFF_W];
    // lane valid_out / saturated are unused here on purpose
    /* verilator lint_off PINCONNECTEMPTY */
    mac_array #(.LANES(LANES), .PIXEL_W(PIXEL_W), .COEFF_W(COEFF_W), .ACC_W(ACC_W)) u_mac (
        .clk(clk), .rst_n(rst_n), .lane_en(computing ? mask : {LANES{1'b0}}),
        .clear(tap == 0), .valid_in(computing), .pixels(lane_pixels),
        .coeff(coeff_sel),
        .valid_out(), .accs(out_accs), .saturated());
    /* verilator lint_on PINCONNECTEMPTY */

    assign out_valid = (state == DONE);
    assign out_mask  = mask;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= LOAD; fill <= 0; x <= 0; tap <= 0;
            trow <= 0; tcol <= 0; row_end <= 0; mask <= 0;
        end else if (frame_start) begin
            state <= LOAD; fill <= 0; x <= 0; tap <= 0; trow <= 0; tcol <= 0;
        end else case (state)
            LOAD: if (col_valid) begin
                fill <= fill + 1;
                x <= last_col ? 0 : x + 1;
                if (group_done) begin
                    state <= COMPUTE;
                    row_end <= last_col;
                    for (j = 0; j < LANES; j = j + 1) mask[j] <= (j + 2 <= fill);
                end
            end
            COMPUTE: begin
                if (tap == 8) begin
                    tap <= 0; trow <= 0; tcol <= 0; state <= DONE;
                end else begin
                    tap <= tap + 1;
                    tcol <= (tcol == 2) ? 0 : tcol + 1;
                    if (tcol == 2) trow <= trow + 1;
                end
            end
            default: begin          // DONE: keep 2 overlap columns
                state <= LOAD;
                fill <= row_end ? 0 : 2;
            end
        endcase
    end

    always @(posedge clk) begin
        if (state == LOAD && col_valid) begin
            w0[fill] <= top; w1[fill] <= mid; w2[fill] <= bot;
        end else if (state == DONE && !row_end) begin
            w0[0] <= w0[COLS-2]; w1[0] <= w1[COLS-2]; w2[0] <= w2[COLS-2];
            w0[1] <= w0[COLS-1]; w1[1] <= w1[COLS-1]; w2[1] <= w2[COLS-1];
        end
    end
endmodule
