`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/23 21:33:54
// Design Name: 
// Module Name: PE_unit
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


module PE_unit(
    input logic clk,EN,clear,RST,
    input logic [7:0]a_in,
    input logic [7:0]b_in,
    output logic [7:0]a_out,
    output logic [7:0]b_out,
    output logic [17:0]acc
    );
    logic [15:0] product;
    assign product = a_in*b_in;
    always @(posedge clk)begin
        if(RST||clear)begin
            acc <=18'd0;
            a_out <=8'd0;
            b_out <=8'd0;
        end
        else if(EN)begin
            acc <= acc + product;
            a_out <= a_in;
            b_out <= b_in;
        end
    end
endmodule
