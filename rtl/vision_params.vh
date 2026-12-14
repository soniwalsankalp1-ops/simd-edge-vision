// Project-wide defaults. Change sizes here, not inside modules.
`ifndef VISION_PARAMS_VH
`define VISION_PARAMS_VH
`define PIXEL_W 8    // unsigned pixel
`define COEFF_W 8    // signed filter coefficient
`define ACC_W   20   // signed accumulator
`define LANES   4
`define IMG_W   32
`define IMG_H   32
`define BLOCK   8    // must be a power of 2
`endif
