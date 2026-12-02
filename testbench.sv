`timescale 1ns/1ps

module testbench;
    logic clk = 0;
    logic [1:0] KEY = 2'b10;  // KEY[0] = 0 holds reset
    logic [9:0] SW = '0;
    logic [9:0] LEDR;
    logic [7:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    logic [31:0] HEX3HEX0;
    logic [15:0] HEX5HEX4;

    top dut (
        .MAX10_CLK1_50(clk),
        .KEY(KEY),
        .SW(SW),
        .LEDR(LEDR),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),
        .HEX4(HEX4),
        .HEX5(HEX5),
        .WriteData(),
        .DataAdr(),
        .MemWrite()
    );

    // cnovert active-low physical outputs back to logical segment values.
    assign HEX3HEX0 = ~{HEX3, HEX2, HEX1, HEX0};
    assign HEX5HEX4 = ~{HEX5, HEX4};

    always #5 clk = ~clk;

    task automatic check_mirror(input logic [9:0] pattern);
        SW = pattern;
        // Give the CPU time to read SW and write all three outputs.
        repeat (8) @(negedge clk);

        if (LEDR     !== pattern ||
            HEX3HEX0 !== {22'b0, pattern} ||
            HEX5HEX4 !== {6'b0, pattern})
            $fatal(1, "SW=%h LEDR=%h HEX3HEX0=%h HEX5HEX4=%h",
                   SW, LEDR, HEX3HEX0, HEX5HEX4);
    endtask

    initial begin
        repeat (2) @(negedge clk);
        KEY[0] = 1'b1;  // Release reset

        check_mirror(10'h155);
        check_mirror(10'h2AA);
        check_mirror(10'h3FF);
        check_mirror(10'h000);

        $display("PASS: All three outputs mirror the switches");
        $finish;
    end
endmodule