`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/28 21:54:16
// Design Name: 
// Module Name: matrix_feeder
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


module matrix_feeder(
    input logic clk,EN,RST,
    input logic start,busy,
    input logic [7:0]matrix_A[3:0][3:0],
    input logic [7:0]matrix_B[3:0][3:0],
    output logic [7:0]A[3:0],
    output logic [7:0]B[3:0]
    );
    logic [2:0] feeder_beat;
    logic accept;
    assign accept = !busy && start && !RST;
    always_ff @(posedge clk)begin
        if(RST)begin
            feeder_beat <=3'd0;
        end
        else if(accept)begin
            feeder_beat <=3'd1;
        end
        else if(EN&&busy&&feeder_beat!=3'd0)begin
            if(feeder_beat ==3'd7)begin
                feeder_beat <= 3'd0;
            end
            else begin
                feeder_beat <= feeder_beat +3'd1;
            end
    end
    end
    always_comb begin
        for(int i=0;i<4;i++)begin
            A[i]=8'd0;
            B[i]=8'd0;
        if(busy&&feeder_beat>=3'd1&&feeder_beat<=3'd7)begin
            if(feeder_beat>=i+1&&feeder_beat<=i+4)begin
            A[i]=matrix_A[i][feeder_beat-i-1];
            B[i]=matrix_B[feeder_beat-i-1][i];
            end
        end
    end
    end
endmodule
