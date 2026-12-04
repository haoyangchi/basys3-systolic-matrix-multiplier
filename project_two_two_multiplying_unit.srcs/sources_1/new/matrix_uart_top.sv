`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 17:07:15
// Design Name: 
// Module Name: matrix_uart_top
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


module matrix_uart_top(
    input  wire       clk,
    input  wire       btnC,
    input  wire       uart_rxd,
    output wire       uart_txd,
    output wire [3:0] led,
    output wire [6:0] seg,
    output wire [3:0] an,
    output wire       dp

);

    // 复位信号
    wire RST;

    // UART接收器与控制器之间的连线
    wire [7:0] rx_data;
    wire rx_valid;
    wire rx_error;

    // 控制器与UART发送器之间的连线
    wire [7:0] tx_data;
    wire tx_start;
    wire tx_busy;
    wire tx_done;

    // 控制器与计算模块之间的矩阵连线
    wire [7:0]  A_buf[3:0][3:0];
    wire [7:0]  B_buf[3:0][3:0];
    wire [17:0] C_result[3:0][3:0];

    // 计算模块的控制与状态连线
    wire core_start;
    wire core_busy;
    wire core_done;

    // 指示灯状态
    wire result_seen;
    wire error_seen;

    wire [3:0] progress; // 新增的进度指示信号

    // 接收器：使用模块默认的100MHz、115200参数
    uart_rx u_rx(
        .clk(clk),
        .RST(RST),
        .rx(uart_rxd),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .rx_error(rx_error)
    );

    // 发送器：使用模块默认的100MHz、115200参数
    uart_tx u_tx(
        .clk(clk),
        .RST(RST),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(uart_txd),
        .tx_busy(tx_busy),
        .tx_done(tx_done)
    );

    // 你已经完成的矩阵计算模块
    matrix_compute_top u_compute(
        .clk(clk),
        .EN(1'b1),
        .RST(RST),
        .start(core_start),
        .matrix_A(A_buf),
        .matrix_B(B_buf),
        .matrix_C(C_result),
        .busy(core_busy),
        .done(core_done)
    );

    // 新增的系统控制器
    matrix_uart_controller u_control(
        .clk(clk),
        .btnC(btnC),
        .RST(RST),

        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .rx_error(rx_error),

        .tx_data(tx_data),
        .tx_start(tx_start),
        .tx_busy(tx_busy),
        .tx_done(tx_done),

        .matrix_A(A_buf),
        .matrix_B(B_buf),
        .matrix_C(C_result),

        .core_start(core_start),
        .core_done(core_done),

        .result_seen(result_seen),
        .error_seen(error_seen),
        .progress(progress)
    );
    matrix_progress_display u_display(
    .clk(clk),
    .RST(RST),
    .progress(progress),
    .seg(seg),
    .an(an),
    .dp(dp)
    );

    // 状态指示灯
    assign led[0] = !RST;
    assign led[1] = core_busy || tx_busy;
    assign led[2] = result_seen;
    assign led[3] = error_seen;

endmodule
