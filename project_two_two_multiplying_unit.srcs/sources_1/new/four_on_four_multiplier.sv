`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/23 23:02:45
// Design Name: 
// Module Name: four_on_four_multiplier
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


module four_on_four_multiplier(
    input logic start,
    input logic clk,EN,RST,
    input logic [7:0]ain[3:0],
    input logic [7:0]bin[3:0],
    output logic [17:0]c[3:0][3:0],
    output logic done,
    output logic busy
    );
    wire [7:0]a_link[3:0][4:0];
    wire [7:0]b_link[4:0][3:0];
    logic [17:0]pe_acc[3:0][3:0];
    logic [3:0] beat;
    logic accept;
    logic pe_en;
    logic pe_clear;
    assign accept   = start && !busy && !RST;
    assign pe_clear = accept; // 接受新任务时清空 PE，避免沿用上次累加值。
    assign pe_en    = EN && busy && (beat >= 4'd1) && (beat <= 4'd10);
    for(genvar i=0;i<4;i++)begin:IN
    assign a_link[i][0]=ain[i];
    assign b_link[0][i]=bin[i];
    end
    for(genvar i=0;i<4;i++)begin:ROW
       for(genvar j=0;j<4;j++)begin:COL
           PE_unit uij(
           .clk(clk),
           .EN(pe_en),
           .clear(pe_clear),
           .RST(RST),
           .a_in(a_link[i][j]),
           .b_in(b_link[i][j]),
           .a_out(a_link[i][j+1]),
           .b_out(b_link[i+1][j]),
           .acc(pe_acc[i][j])
        );
       end
    end
   always_ff @(posedge clk) begin
    if (RST) begin
        beat <= 4'd0;
        busy <= 1'b0;
        done <= 1'b0;

        for (int i = 0; i < 4; i++) begin
            for (int j = 0; j < 4; j++) begin
                c[i][j] <= 18'd0;
            end
        end
    end else begin
        done <= 1'b0;              // 每拍默认拉低，完成时才置 1

        if (accept) begin          // E0：开始一笔新任务
            busy <= 1'b1;
            beat <= 4'd1;          // 沿后准备 E1
        end else if (busy && EN) begin
            if (beat == 4'd11) begin
                c    <= pe_acc;    // E11：保存全部 16 个最终结果
                busy <= 1'b0;
                done <= 1'b1;
                beat <= 4'd0;
            end else begin
                beat <= beat + 4'd1;
            end
        end
    end
end

endmodule
