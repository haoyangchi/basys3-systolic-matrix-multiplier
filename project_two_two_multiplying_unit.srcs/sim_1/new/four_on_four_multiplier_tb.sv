`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/25 17:48:47
// Design Name: 
// Module Name: four_on_four_multiplier_tb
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

module four_on_four_multiplier_tb();

    // 时钟和控制信号
    logic clk;
    logic RST;
    logic EN;
    logic start;
    logic busy;
    logic done;

    // 提供给新顶层的完整矩阵
    logic [7:0] A_buf[3:0][3:0];
    logic [7:0] B_buf[3:0][3:0];

    // 接收新顶层输出的结果矩阵
    logic [17:0] c[3:0][3:0];

    // 保留你原来的第一组测试数据
    logic [7:0] A[3:0][3:0] = '{
        '{11, 22, 11, 22},
        '{ 1,  2,  3,  4},
        '{55, 66, 77, 88},
        '{ 5,  6,  7,  8}
    };

    logic [7:0] B[3:0][3:0] = '{
        '{1, 0, 0, 0},
        '{0, 1, 0, 0},
        '{0, 0, 1, 0},
        '{0, 0, 0, 1}
    };

    // 被测对象改为新的计算子系统顶层
    matrix_compute_top dut (
        .clk      (clk),
        .EN       (EN),
        .RST      (RST),
        .start    (start),

        .matrix_A (A_buf),
        .matrix_B (B_buf),

        .matrix_C (c),
        .busy     (busy),
        .done     (done)
    );

    // 时钟周期为 10 ns
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // 执行一次矩阵乘法，并检查时序和结果
    task automatic run_matrix (
        input  string      case_name,
        input  logic [7:0] matrix_a[3:0][3:0],
        input  logic [7:0] matrix_b[3:0][3:0],
        output int unsigned mismatches
    );

        mismatches = 0;

        // E0 前：准备完整矩阵，然后提出启动请求
        @(negedge clk);
        A_buf = matrix_a;
        B_buf = matrix_b;
        start = 1'b1;

        // E0：核心和供数器同时接受启动
        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(
                1,
                "E0: busy=%b done=%b, expected 1/0",
                busy,
                done
            );

        // 撤销 start，第一组输入由硬件供数器自动准备
        @(negedge clk);
        start = 1'b0;

        $display("---开始测试 %s---", case_name);

        // E1～E10：硬件自动供数，TB 只等待并检查状态
        for (int t = 1; t <= 10; t++) begin
            @(posedge clk);
            #1;

            if (busy !== 1'b1 || done !== 1'b0)
                $fatal(
                    1,
                    "E%0d: busy=%b done=%b, expected 1/0",
                    t,
                    busy,
                    done
                );
        end

        // E11：核心保存结果，done 拉高，busy 拉低
        @(posedge clk);
        #1;

        if (done !== 1'b1 || busy !== 1'b0)
            $fatal(
                1,
                "E11: busy=%b done=%b, expected 0/1",
                busy,
                done
            );

        // 打印硬件计算结果
        $display("---计算完成输出结果矩阵c---");

        for (int i = 0; i < 4; i++) begin
            $write("{");

            for (int j = 0; j < 4; j++) begin
                $write(" %0d", c[i][j]);
            end

            $display(" }");
        end

        // 用普通矩阵乘法独立计算参考结果，并逐项比较
        for (int i = 0; i < 4; i++) begin
            for (int j = 0; j < 4; j++) begin
                int unsigned expected;

                expected = 0;

                for (int k = 0; k < 4; k++) begin
                    expected += matrix_a[i][k] * matrix_b[k][j];
                end

                if (c[i][j] !== expected[17:0]) begin
                    $display(
                        "FAIL C[%0d][%0d]: got %0d, expected %0d",
                        i,
                        j,
                        c[i][j],
                        expected
                    );

                    mismatches++;
                end
            end
        end

        // E12：检查 done 只持续一个时钟周期
        @(posedge clk);
        #1;

        if (done !== 1'b0 || busy !== 1'b0)
            $fatal(
                1,
                "E12: busy=%b done=%b, expected 0/0",
                busy,
                done
            );

    endtask

    // 主测试流程
    initial begin
        int unsigned errors;

        // 初始化控制信号
        RST   = 1'b1;
        EN    = 1'b0;
        start = 1'b0;

        // 初始化提供给 DUT 的矩阵输入
        for (int i = 0; i < 4; i++) begin
            for (int j = 0; j < 4; j++) begin
                A_buf[i][j] = 8'd0;
                B_buf[i][j] = 8'd0;
            end
        end

        // 保持复位经过一个上升沿
        @(posedge clk);
        #1;

        RST   = 1'b0;
        EN    = 1'b1;

        // 第一组：A × 单位矩阵
        run_matrix("A x I", A, B, errors);

        if (errors != 0)
            $fatal(1, "A x I: %0d mismatches", errors);

        // 第二组：全 255 矩阵 × 全 255 矩阵
        for (int i = 0; i < 4; i++) begin
            for (int j = 0; j < 4; j++) begin
                A[i][j] = 8'd255;
                B[i][j] = 8'd255;
            end
        end

        run_matrix("all 255 x all 255", A, B, errors);

        if (errors != 0)
            $fatal(
                1,
                "all 255 x all 255: %0d mismatches",
                errors
            );

        // 第三组：零矩阵 × 全 255 矩阵
        for (int i = 0; i < 4; i++) begin
            for (int j = 0; j < 4; j++) begin
                A[i][j] = 8'd0;
            end
        end

        run_matrix("zero x all 255", A, B, errors);

        if (errors != 0)
            $fatal(
                1,
                "zero x all 255: %0d mismatches",
                errors
            );

        $display("PASS: all 3 matrix tests and E0-E12 handshakes");
        $finish;
    end

endmodule
