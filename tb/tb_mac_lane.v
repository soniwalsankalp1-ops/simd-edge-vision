`timescale 1ns/1ps
module tb_mac_lane;
    reg clk = 0, rst_n = 0, en = 1, clear = 0, valid_in = 0;
    reg [7:0] pixel = 0;
    reg signed [7:0] coeff = 0;
    wire valid_out, saturated;
    wire signed [19:0] acc;
    integer model = 0, errors = 0, i;
    reg model_sat = 0;

    mac_lane dut (.clk(clk), .rst_n(rst_n), .en(en), .clear(clear),
        .valid_in(valid_in), .pixel(pixel), .coeff(coeff),
        .valid_out(valid_out), .acc(acc), .saturated(saturated));

    always #5 clk = ~clk;

    task step(input e, input c, input v, input [7:0] p, input signed [7:0] k);
        begin
            @(negedge clk);
            en = e; clear = c; valid_in = v; pixel = p; coeff = k;
            if (e && c) begin model = 0; model_sat = 0; end
            if (e && v) begin
                model = model + $signed({1'b0, p}) * k;
                if (model >  524287) begin model =  524287; model_sat = 1; end
                if (model < -524288) begin model = -524288; model_sat = 1; end
            end
            @(posedge clk); #1;
            if (acc !== model || saturated !== model_sat || valid_out !== (e && v)) begin
                errors = errors + 1;
                $display("FAIL t=%0t acc=%0d expected=%0d", $time, acc, model);
            end
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;
        step(1, 1, 1, 100, 2);
        for (i = 0; i < 40; i = i + 1) step(1, 0, 1, 255, 127);    // positive limit
        step(1, 1, 1, 10, -1);
        for (i = 0; i < 40; i = i + 1) step(1, 0, 1, 255, -128);   // negative limit
        step(1, 1, 0, 0, 0);                                       // clear only
        step(0, 1, 1, 50, 5);                                      // disabled lane holds
        for (i = 0; i < 2000; i = i + 1)
            step($urandom % 8 != 0, $urandom % 16 == 0, $urandom % 4 != 0,
                 $urandom, $urandom);
        if (errors == 0) $display("PASS");
        else $display("%0d errors", errors);
        $finish;
    end
endmodule
