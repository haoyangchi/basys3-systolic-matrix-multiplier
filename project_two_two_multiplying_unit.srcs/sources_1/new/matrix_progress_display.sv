`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/03 20:05:53
// Design Name: 
// Module Name: matrix_progress_display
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


module matrix_progress_display(
    input  wire       clk,
    input  wire       RST,
    input  wire [3:0] progress,

    output reg  [6:0] seg,
    output reg  [3:0] an,
    output wire       dp
);

    // 100 MHz 时钟下，每 100000 拍切换一位，即 1 ms。
    reg [16:0] scan_count;
    reg [1:0]  scan_sel;

    // seg[6:0] 对应 g f e d c b a，低电平点亮。
    localparam [6:0] SEG_1    = 7'b1111001;
    localparam [6:0] SEG_2    = 7'b0100100;
    localparam [6:0] SEG_3    = 7'b0110000;
    localparam [6:0] SEG_4    = 7'b0011001;
    localparam [6:0] SEG_DASH = 7'b0111111;
    localparam [6:0] SEG_OFF  = 7'b1111111;

    // 小数点始终关闭。
    assign dp = 1'b1;

    // 扫描计数器：依次选择四位数码管。
    always @(posedge clk) begin
        if (RST) begin
            scan_count <= 17'd0;
            scan_sel   <= 2'd0;
        end else if (scan_count == 17'd99999) begin
            scan_count <= 17'd0;
            scan_sel   <= scan_sel + 2'd1;
        end else begin
            scan_count <= scan_count + 17'd1;
        end
    end

    // 根据当前扫描位置，选择位选信号和显示图案。
    always @(*) begin
        an  = 4'b1111;
        seg = SEG_OFF;

        if (!RST) begin
            case (scan_sel)
                2'd0: begin
                    // 最左边一位：第一环节。
                    an  = 4'b0111;
                    seg = progress[0] ? SEG_1 : SEG_DASH;
                end

                2'd1: begin
                    // 左边第二位：第二环节。
                    an  = 4'b1011;
                    seg = progress[1] ? SEG_2 : SEG_DASH;
                end

                2'd2: begin
                    // 左边第三位：第三环节。
                    an  = 4'b1101;
                    seg = progress[2] ? SEG_3 : SEG_DASH;
                end

                2'd3: begin
                    // 最右边一位：第四环节。
                    an  = 4'b1110;
                    seg = progress[3] ? SEG_4 : SEG_DASH;
                end

                default: begin
                    an  = 4'b1111;
                    seg = SEG_OFF;
                end
            endcase
        end
    end

endmodule
