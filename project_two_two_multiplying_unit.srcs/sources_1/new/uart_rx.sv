`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 16:40:00
// Design Name: 
// Module Name: uart_rx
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


module uart_rx #(
    parameter integer CLK_HZ = 100_000_000,
    parameter integer BAUD   = 115200
)(
    input  logic       clk,
    input  logic       RST,
    input  logic       rx,

    output logic [7:0] rx_data,
    output logic       rx_valid,
    output logic       rx_error
);

    // 一个串口位对应多少个系统时钟周期，四舍五入取整。
    // 本项目：BIT_TICKS = 868，HALF_TICKS = 434。
    // 参数设置需要保证 BIT_TICKS >= 2。
    localparam integer BIT_TICKS =
        (CLK_HZ + BAUD / 2) / BAUD;

    localparam integer HALF_TICKS = BIT_TICKS / 2;

    localparam integer COUNT_W =
        (BIT_TICKS <= 1) ? 1 : $clog2(BIT_TICKS);

    // 外部串口信号与 clk 不同步，先经过两级寄存器。
    (* ASYNC_REG = "TRUE" *) logic rx_meta;
    (* ASYNC_REG = "TRUE" *) logic rx_sync;

    always_ff @(posedge clk) begin
        if (RST) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    typedef enum logic [2:0] {
        S_IDLE,
        S_START,
        S_DATA,
        S_STOP,
        S_WAIT_HIGH
    } state_t;

    state_t state;

    logic [COUNT_W-1:0] count;
    logic [2:0]        bit_index;
    logic [7:0]        shift_reg;

    always_ff @(posedge clk) begin
        if (RST) begin
            state     <= S_IDLE;
            count     <= '0;
            bit_index <= 3'd0;
            shift_reg <= 8'd0;

            rx_data   <= 8'd0;
            rx_valid  <= 1'b0;
            rx_error  <= 1'b0;
        end else begin
            // 默认拉低，收到字节或出现错误时只拉高一拍。
            rx_valid <= 1'b0;
            rx_error <= 1'b0;

            case (state)

                // 空闲时串口为高，发现低电平后检查起始位。
                S_IDLE: begin
                    count     <= '0;
                    bit_index <= 3'd0;

                    if (rx_sync == 1'b0)
                        state <= S_START;
                end

                // 等待半个位周期，在起始位中间再次确认。
                S_START: begin
                    if (count == HALF_TICKS - 1) begin
                        count <= '0;

                        if (rx_sync == 1'b0)
                            state <= S_DATA;
                        else
                            state <= S_IDLE;
                    end else begin
                        count <= count + 1'b1;
                    end
                end

                // 每隔一个位周期采样一次，低位先接收。
                S_DATA: begin
                    if (count == BIT_TICKS - 1) begin
                        count <= '0;
                        shift_reg[bit_index] <= rx_sync;

                        if (bit_index == 3'd7) begin
                            state <= S_STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        count <= count + 1'b1;
                    end
                end

                // 8 位数据接收完毕，检查停止位是否为高。
                S_STOP: begin
                    if (count == BIT_TICKS - 1) begin
                        count <= '0;

                        if (rx_sync == 1'b1) begin
                            rx_data  <= shift_reg;
                            rx_valid <= 1'b1;
                            state    <= S_IDLE;
                        end else begin
                            rx_error <= 1'b1;
                            state    <= S_WAIT_HIGH;
                        end
                    end else begin
                        count <= count + 1'b1;
                    end
                end

                // 停止位异常后，等待线路恢复高电平。
                S_WAIT_HIGH: begin
                    count <= '0;

                    if (rx_sync == 1'b1)
                        state <= S_IDLE;
                end

                default: begin
                    state     <= S_IDLE;
                    count     <= '0;
                    bit_index <= 3'd0;
                end

            endcase
        end
    end

endmodule
