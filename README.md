# SIMD Edge-Vision Accelerator

4-lane SIMD chip with a 3x3 image filter and block change detector,
taken from Verilog to a SkyWater 130 nm layout with LibreLane.
Built with AI assistance.

## Results
- DRC, LVS, antenna, setup and hold checks pass at 33 MHz
- Die area about 0.23 mm2
- Filter core: 2.95x faster with 4 lanes than 1 (simulation, 64x8 frame)
- Gate-level functional simulation passes

## Limitations
- 0 slew violations in all 9 timing corners; 103 fanout violations remain
- Not ready for fabrication

## Run the chip test
    iverilog -g2012 -I rtl rtl/*.v tb/tb_vision_chip.v -o sim_chip
    vvp sim_chip
