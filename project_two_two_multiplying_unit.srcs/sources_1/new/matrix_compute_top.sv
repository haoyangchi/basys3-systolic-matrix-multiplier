`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/29 11:48:13
// Design Name: 
// Module Name: matrix_compute_top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module matrix_compute_top(
    input logic clk,EN,RST,start,
    input logic [7:0]matrix_A[3:0][3:0],
    input logic [7:0]matrix_B[3:0][3:0],
    output logic [17:0]matrix_C[3:0][3:0],
    output logic busy,done
    );
    wire [7:0]ain[3:0];
    wire [7:0]bin[3:0];
    matrix_feeder dut(
        .clk(clk),
        .busy(busy),
        .RST(RST),
        .start(start),
        .matrix_A(matrix_A),
        .matrix_B(matrix_B),
        .EN(EN),
        .A(ain),
        .B(bin)
    );
    four_on_four_multiplier dut1(
        .start(start),
        .clk(clk),
        .RST(RST),
        .EN(EN),
        .ain(ain),
        .bin(bin),
        .done(done),
        .busy(busy),
        .c(matrix_C)
    );
endmodule
