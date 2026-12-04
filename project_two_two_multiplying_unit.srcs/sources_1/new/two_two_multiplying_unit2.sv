`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/08 20:56:34
// Design Name: 
// Module Name: two_two_multiplying_unit2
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


module two_two_multiplying_unit2(
    input [7:0] data_in,
    input wire EN,RST,CLEAR,clk,
    output reg [17:0]c1 [1:0][1:0]// c matrix
    
    );
    integer i,j;
    reg [7:0]a1 [1:0][1:0];
    reg [7:0]b1 [1:0][1:0];
    reg [2:0] input_index;
    reg input_ready;
    reg calculate_done;
    always @(posedge clk)begin
        if(RST||CLEAR)begin
            input_index <= 3'd0;
            input_ready <= 1'd0;
            calculate_done <= 1'd0;
            c1[0][0]<=18'd0;
            c1[0][1]<=18'd0;
            c1[1][0]<=18'd0;
            c1[1][1]<=18'd0;
        end
        else if(EN)begin
            if(!input_ready)begin
            case(input_index)
            3'd0:a1[0][0]<=data_in;
            3'd1:a1[1][0]<=data_in;
            3'd2:a1[0][1]<=data_in;
            3'd3:a1[1][1]<=data_in;
            3'd4:b1[0][0]<=data_in;
            3'd5:b1[1][0]<=data_in;
            3'd6:b1[0][1]<=data_in;
            3'd7:b1[1][1]<=data_in;
            endcase
            
            if(input_index==3'd7)
            input_ready <=1'b1;
            else 
            input_index <= input_index +3'd1;
            end

            else if(!calculate_done)begin
                for(i=1'd0;i<=1'd1;i=i+1'd1)begin
                for(j=1'd0;j<=1'd1;j=j+1'd1)begin
                    c1[i][j] <=a1[i][0]*b1[0][j]
                    +a1[i][1]*b1[1][j];
                end
            end
            calculate_done <=1'd1;
        end
    end
    end
endmodule
