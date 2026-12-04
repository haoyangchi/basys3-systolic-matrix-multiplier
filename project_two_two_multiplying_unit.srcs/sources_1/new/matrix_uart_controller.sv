`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 17:09:36
// Design Name: 
// Module Name: matrix_uart_controller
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

module matrix_uart_controller(
    input  wire clk,
    input  wire btnC,
    output wire RST,

    // 接收器提供的字节与状态
    input  wire [7:0] rx_data,
    input  wire       rx_valid,
    input  wire       rx_error,

    // 交给发送器的字节与启动命令
    output reg  [7:0] tx_data,
    output reg        tx_start,
    input  wire       tx_busy,
    input  wire       tx_done,

    // 保存输入矩阵，读取计算结果
    output reg  [7:0]  matrix_A[3:0][3:0],
    output reg  [7:0]  matrix_B[3:0][3:0],
    input  wire [17:0] matrix_C[3:0][3:0],

    output reg  core_start,
    input  wire core_done,

    output reg result_seen,
    output reg [3:0] progress,
    output reg error_seen
);

    // =====================================================
    // 1. 启动复位和按钮同步
    // =====================================================

    reg [15:0] power_count = 16'd0;

    (* ASYNC_REG = "TRUE" *) reg btn_d1 = 1'b0;
    (* ASYNC_REG = "TRUE" *) reg btn_d2 = 1'b0;

    always @(posedge clk) begin
        if (power_count != 16'hFFFF)
            power_count <= power_count + 1'b1;

        btn_d1 <= btnC;
        btn_d2 <= btn_d1;
    end

    assign RST = (power_count != 16'hFFFF) || btn_d2;

    // =====================================================
    // 2. 状态编号
    // localparam只是给固定数字起一个容易理解的名字。
    // =====================================================

    localparam [2:0] WAIT_A5   = 3'd0;
    localparam [2:0] WAIT_5A   = 3'd1;
    localparam [2:0] READ_SEQ  = 3'd2;
    localparam [2:0] READ_DATA = 3'd3;
    localparam [2:0] CHECK_CRC = 3'd4;
    localparam [2:0] WAIT_CORE = 3'd5;
    localparam [2:0] SEND_BYTE = 3'd6;
    localparam [2:0] WAIT_TX   = 3'd7;

    reg [2:0] state;

    reg [7:0] packet_seq;
    reg [7:0] rx_crc;
    reg [7:0] tx_crc;

    reg [4:0] payload_index;
    reg [5:0] tx_position;
    reg [3:0] result_index;
    reg [1:0] result_byte;

    // 100MHz下，5,000,000拍对应50ms。
    reg [22:0] gap_count;

    wire receiving;
    wire partial_frame;

    assign receiving =
        (state == WAIT_A5)   ||
        (state == WAIT_5A)   ||
        (state == READ_SEQ)  ||
        (state == READ_DATA) ||
        (state == CHECK_CRC);

    assign partial_frame =
        receiving && (state != WAIT_A5);

    integer i;
    integer j;

    // =====================================================
    // 3. 一个字节的CRC计算
    // =====================================================

    function [7:0] crc8_next;
        input [7:0] old_crc;
        input [7:0] byte_data;

        reg [7:0] value;
        integer k;

        begin
            value = old_crc ^ byte_data;

            for (k = 0; k < 8; k = k + 1) begin
                if (value[7] == 1'b1)
                    value = (value << 1) ^ 8'h07;
                else
                    value = value << 1;
            end

            crc8_next = value;
        end
    endfunction

    // =====================================================
    // 4. 选出下一个要发送的字节
    // =====================================================

    wire [17:0] current_result;
    reg  [7:0] send_data;

    assign current_result =
        matrix_C[result_index[1:0]][result_index[3:2]];

    always @(*) begin
        case (tx_position)
            6'd0:  send_data = 8'h5A;
            6'd1:  send_data = 8'hA5;
            6'd2:  send_data = packet_seq;
            6'd51: send_data = tx_crc;

            default: begin
                case (result_byte)
                    2'd0: send_data = current_result[7:0];
                    2'd1: send_data = current_result[15:8];
                    default:
                        send_data = {6'b0, current_result[17:16]};
                endcase
            end
        endcase
    end

    // =====================================================
    // 5. 接收、计算、回传的控制过程
    // =====================================================

    always @(posedge clk) begin
        if (RST) begin
            state         <= WAIT_A5;

            packet_seq    <= 8'd0;
            rx_crc        <= 8'd0;
            tx_crc        <= 8'd0;

            payload_index <= 5'd0;
            tx_position   <= 6'd0;
            result_index  <= 4'd0;
            result_byte   <= 2'd0;
            gap_count     <= 23'd0;

            core_start    <= 1'b0;
            tx_start      <= 1'b0;
            tx_data       <= 8'd0;

            result_seen   <= 1'b0;
            error_seen    <= 1'b0;
            progress      <= 4'd0;

            for (i = 0; i < 4; i = i + 1) begin
                for (j = 0; j < 4; j = j + 1) begin
                    matrix_A[i][j] <= 8'd0;
                    matrix_B[i][j] <= 8'd0;
                end
            end
        end else begin
            // 启动命令默认拉低，触发时只高一拍。
            core_start <= 1'b0;
            tx_start   <= 1'b0;

            // 请求尚未收完时，检查字节间隔。
            if (!partial_frame || rx_valid || rx_error)
                gap_count <= 23'd0;
            else if (gap_count != 23'd4_999_999)
                gap_count <= gap_count + 1'b1;

            if (receiving && rx_error) begin
                state      <= WAIT_A5;
                error_seen <= 1'b1;
            end else if (
                partial_frame &&
                !rx_valid &&
                gap_count == 23'd4_999_999
            ) begin
                state      <= WAIT_A5;
                gap_count  <= 23'd0;
                error_seen <= 1'b1;
            end else begin
                case (state)

                    // 等待第一个帧头字节A5。
                    WAIT_A5: begin
                        if (rx_valid && rx_data == 8'hA5)
                            state <= WAIT_5A;
                    end

                    // 等待第二个帧头字节5A。
                    WAIT_5A: begin
                        if (rx_valid) begin
                            if (rx_data == 8'h5A)begin
                                // 收到完整帧头，准备接收序号。
                                state <= READ_SEQ;
                                progress <= 4'd1;
                        end
                        else if (rx_data != 8'hA5)
                                state <= WAIT_A5;
                        end
                    end

                    // 保存请求序号，并开始计算CRC。
                    READ_SEQ: begin
                        if (rx_valid) begin
                            packet_seq <= rx_data;
                            rx_crc <= crc8_next(8'd0, rx_data);
                            payload_index <= 5'd0;
                            state <= READ_DATA;
                        end
                    end

                    // 按列接收A、B的32个矩阵数据字节。
                    READ_DATA: begin
                        if (rx_valid) begin
                            if (payload_index[4] == 1'b0)
                                matrix_A[payload_index[1:0]]
                                        [payload_index[3:2]] <= rx_data;
                            else
                                matrix_B[payload_index[1:0]]
                                        [payload_index[3:2]] <= rx_data;

                            rx_crc <= crc8_next(rx_crc, rx_data);

                            if (payload_index == 5'd31)
                                state <= CHECK_CRC;
                            else
                                payload_index <= payload_index + 1'b1;
                        end
                    end

                    // 校验成功才允许启动矩阵计算。
                    CHECK_CRC: begin
                        if (rx_valid) begin
                            if (rx_data == rx_crc) begin
                                core_start  <= 1'b1;
                                result_seen <= 1'b0;
                                error_seen  <= 1'b0;
                                progress[1] <= 1'b1;
                                state       <= WAIT_CORE;
                            end else begin
                                error_seen <= 1'b1;
                                state      <= WAIT_A5;
                            end
                        end
                    end

                    // 等待已有计算模块给出done。
                    WAIT_CORE: begin
                        if (core_done) begin
                            result_seen  <= 1'b1;
                            progress[2]   <= 1'b1;
                            tx_position  <= 6'd0;
                            result_index <= 4'd0;
                            result_byte  <= 2'd0;
                            tx_crc       <= 8'd0;
                            state        <= SEND_BYTE;
                        end
                    end

                    // 准备一个字节，并启动发送。
                    SEND_BYTE: begin
                        if (!tx_busy) begin
                            tx_data  <= send_data;
                            tx_start <= 1'b1;

                            if (tx_position >= 6'd2 &&
                                tx_position <= 6'd50)
                                tx_crc <= crc8_next(tx_crc, send_data);

                            state <= WAIT_TX;
                        end
                    end

                    // 等待本字节真正发送结束。
                    WAIT_TX: begin
                        if (tx_done) begin
                            if (tx_position == 6'd51) begin
                                progress[3] <= 1'b1;
                                state <= WAIT_A5;
                            end else begin
                                tx_position <= tx_position + 1'b1;

                                if (tx_position >= 6'd3 &&
                                    tx_position <= 6'd50) begin

                                    if (result_byte == 2'd2) begin
                                        result_byte <= 2'd0;

                                        if (result_index != 4'd15)
                                            result_index <=
                                                result_index + 1'b1;
                                    end else begin
                                        result_byte <= result_byte + 1'b1;
                                    end
                                end

                                state <= SEND_BYTE;
                            end
                        end
                    end

                    default: begin
                        state <= WAIT_A5;
                    end

                endcase
            end
        end
    end

endmodule