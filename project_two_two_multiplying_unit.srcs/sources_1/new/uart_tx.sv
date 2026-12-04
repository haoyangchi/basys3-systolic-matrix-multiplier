`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 16:47:59
// Design Name: 
// Module Name: uart_tx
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

module uart_tx #(
    parameter integer CLK_HZ = 100_000_000,
    parameter integer BAUD   = 115200
)(
    input  logic       clk,
    input  logic       RST,

    input  logic       tx_start,
    input  logic [7:0] tx_data,

    output logic       tx,
    output logic       tx_busy,
    output logic       tx_done
);

    // 一个串口位对应的系统时钟周期数。
    // 100 MHz、115200 波特率时，BIT_TICKS = 868。
    // 参数设置需要保证 BIT_TICKS >= 2。
    localparam integer BIT_TICKS =
        (CLK_HZ + BAUD / 2) / BAUD;

    localparam integer COUNT_W =
        (BIT_TICKS <= 1) ? 1 : $clog2(BIT_TICKS);

    typedef enum logic [1:0] {
        S_IDLE,
        S_START,
        S_DATA,
        S_STOP
    } state_t;

    state_t state;

    logic [COUNT_W-1:0] count;
    logic [2:0]        bit_index;
    logic [7:0]        data_buf;

    always_ff @(posedge clk) begin
        if (RST) begin
            state     <= S_IDLE;
            count     <= '0;
            bit_index <= 3'd0;
            data_buf  <= 8'd0;

            tx        <= 1'b1;
            tx_busy   <= 1'b0;
            tx_done   <= 1'b0;
        end else begin
            // 完成标志只保持一个系统时钟周期。
            tx_done <= 1'b0;

            case (state)

                // 空闲：等待发送一个字节的请求。
                S_IDLE: begin
                    tx        <= 1'b1;
                    tx_busy   <= 1'b0;
                    count     <= '0;
                    bit_index <= 3'd0;

                    if (tx_start) begin
                        data_buf <= tx_data;
                        tx       <= 1'b0;
                        tx_busy  <= 1'b1;
                        state    <= S_START;
                    end
                end

                // 起始位：保持低电平一个完整位周期。
                S_START: begin
                    if (count == BIT_TICKS - 1) begin
                        count <= '0;
                        tx    <= data_buf[0];
                        state <= S_DATA;
                    end else begin
                        count <= count + 1'b1;
                    end
                end

                // 数据位：依次发送 D0～D7，每位保持一个位周期。
                S_DATA: begin
                    if (count == BIT_TICKS - 1) begin
                        count <= '0;

                        if (bit_index == 3'd7) begin
                            tx    <= 1'b1;
                            state <= S_STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                            tx <= data_buf[bit_index + 1'b1];
                        end
                    end else begin
                        count <= count + 1'b1;
                    end
                end

                // 停止位：保持高电平一个完整位周期。
                S_STOP: begin
                    if (count == BIT_TICKS - 1) begin
                        count   <= '0;
                        tx_busy <= 1'b0;
                        tx_done <= 1'b1;
                        state   <= S_IDLE;
                    end else begin
                        count <= count + 1'b1;
                    end
                end

                default: begin
                    state     <= S_IDLE;
                    count     <= '0;
                    bit_index <= 3'd0;
                    tx        <= 1'b1;
                    tx_busy   <= 1'b0;
                end

            endcase
        end
    end

endmodule