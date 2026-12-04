`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/08 21:12:07
// Design Name: 
// Module Name: two_two_multiplying_unit_sim1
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


/*module two_two_multiplying_unit_sim1;
    reg [7:0]data_in;
    reg clk=1'b0;
    reg EN,RST,CLEAR;
    wire [17:0]c1[1:0][1:0];
    integer i,j;
    two_two_multiplying_unit2 uut(
        .data_in(data_in),
        .EN(EN),
        .RST(RST),
        .CLEAR(CLEAR),
        .clk(clk),
        .c1(c1)
    );
    always #50 clk=~clk;
    initial begin
        EN=0;RST=1;CLEAR=0;
        for(i=0;i<=1;i=i+1)begin
            for(j=0;j<=1;j=j+1)begin
                a1[i][j]=8'd0;
                b1[i][j]=8'd0;
            end
        end
        @(posedge clk);
        #10;
        if(c1[0][0]!==18'd0||c1[0][1]!==18'd0||c1[1][0]!==18'd0||c1[1][1]!==18'd0)begin
            $fatal(1,"failed reset");
        end
       @(negedge clk);
       RST=0;CLEAR=0;EN=1;
       a1[0][0]=8'd25;a1[0][1]=8'd30;a1[1][0]=8'd35;a1[1][1]=8'd40;
       b1[0][0]=8'd19;b1[0][1]=8'd24;b1[1][0]=8'd29;b1[1][1]=8'd34;
       @(posedge clk);
       #10
       $display("C = [%0d %0d; %0d %0d]", c1[0][0],c1[0][1],c1[1][0],c1[1][1]);
       if(c1[0][0]!==18'd1345||c1[0][1]!==18'd1620||c1[1][0]!==18'd1825||c1[1][1]!==18'd2200)begin
           $fatal(1,"failed multiplication");
       end
       $display("pass: reset and one matrix");
       $finish;
    end
initial begin
    #1000;
    $fatal(1,"timeout");
    end
endmodule
*/
`timescale 1ns / 1ps  // 时间单位为 1ns，时间精度为 1ps；所以 #5 表示等待 5ns。

module two_two_multiplying_unit2_tb;  // 仿真顶层模块，不需要对外输入输出端口。

    // ==================== 1. 定义测试信号 ====================

    reg clk = 1'b0;             // TB 产生时钟，初始值为 0。
    reg EN;                    // TB 控制使能：1 表示允许接收或计算，0 表示暂停。
    reg RST;                   // TB 控制同步复位，高电平有效。
    reg CLEAR;                 // TB 控制清除，高电平有效。
    reg [7:0] data_in;          // TB 每次通过这 8 位输入一个矩阵元素。

    wire [17:0] c1 [1:0][1:0]; // 接收被测模块输出的四个 18 位结果。

    integer k;                 // 供测试流程中的循环使用，不是被测设计中的计数器。

    // ==================== 2. 连接被测模块 ====================

    two_two_multiplying_unit2 dut ( // 实例化你的设计，实例名称为 dut。
        .data_in(data_in),          // 左边是设计的端口名，右边是 TB 中的信号名。
        .EN(EN),                   // 将 TB 的 EN 连接到设计的 EN。
        .RST(RST),                 // 将 TB 的 RST 连接到设计的 RST。
        .CLEAR(CLEAR),             // 将 TB 的 CLEAR 连接到设计的 CLEAR。
        .clk(clk),                 // 将 TB 产生的时钟连接到设计。
        .c1(c1)                    // 将设计的结果输出连接到 TB 的 c1。
    );                             // 结束模块实例化。

    // ==================== 3. 产生时钟 ====================

    always #5 clk = ~clk;       // 每 5ns 翻转一次，完整周期为 10ns。

    // ==================== 4. 定义“发送一个元素”的任务 ====================

    task automatic send_word(input [7:0] value); // 定义可重复调用的流程，value 是本次要发送的数。
        begin                                   // 开始任务中的顺序语句。
            @(negedge clk);                     // 等待下降沿，再修改输入，避开设计采样的上升沿。
            EN = 1'b1;                          // 允许设计在下一个上升沿接收数据。
            data_in = value;                    // 将本次数据放到输入端口上。
            @(posedge clk);                     // 等待上升沿，设计在这个沿接收数据。
            #1;                                 // 等待 1ns，让设计中的非阻塞赋值完成更新。
        end                                     // 结束任务中的顺序语句。
    endtask                                     // 结束 send_word 任务定义。

    // ==================== 5. 定义“检查整个结果矩阵”的任务 ====================

    task automatic check_matrix(                // 定义检查任务，用来比较实际值和期望值。
        input [17:0] expected00,                // 期望的 C00。
        input [17:0] expected01,                // 期望的 C01。
        input [17:0] expected10,                // 期望的 C10。
        input [17:0] expected11,                // 期望的 C11。
        input string test_name                  // 本次检查的名称，用于定位失败位置。
    );                                          // 结束任务参数列表。
        begin                                   // 开始检查流程。
            if (c1[0][0] !== expected00 ||       // C00 不相等或含未知值，就判为失败条件。
                c1[0][1] !== expected01 ||       // 同样检查 C01；|| 表示“或者”。
                c1[1][0] !== expected10 ||       // 同样检查 C10。
                c1[1][1] !== expected11) begin   // 同样检查 C11；任意一个不匹配就进入此分支。

                $display("FAIL: %s, time=%0t",   // 打印失败的测试名称以及当前仿真时间。
                         test_name, $time);      // 为上一行的两个格式占位符提供值。

                $display("Actual   C = [%0d %0d; %0d %0d]", // 打印实际输出。
                         c1[0][0], c1[0][1],    // 第一行的两个实际结果。
                         c1[1][0], c1[1][1]);   // 第二行的两个实际结果。

                $display("Expected C = [%0d %0d; %0d %0d]", // 打印期望输出。
                         expected00, expected01, // 第一行的两个期望结果。
                         expected10, expected11);// 第二行的两个期望结果。

                $fatal(1, "Matrix check failed"); // 报告致命错误并终止仿真。
            end                                  // 结束失败处理分支。

            $display("PASS: %s", test_name);      // 没有失败，说明本次检查通过。
        end                                      // 结束检查流程。
    endtask                                      // 结束 check_matrix 任务定义。

    // ==================== 6. 主测试流程 ====================

    initial begin                                // 此流程从仿真开始时启动，只执行一次。

        // ---------- 测试一：同步复位 ----------

        EN = 1'b1;                               // 故意保持 EN=1，检查复位是否仍具有优先级。
        RST = 1'b1;                              // 请求复位。
        CLEAR = 1'b0;                            // 暂时不使用 CLEAR。
        data_in = 8'd99;                         // 提供一个非零输入，复位期间不应接收它。

        @(posedge clk);                          // 等待上升沿，让同步复位真正生效。
        #1;                                      // 等待输出寄存器完成更新。

        check_matrix(0, 0, 0, 0, "reset");        // 检查四个输出是否全部清零。

        @(negedge clk);                          // 在下降沿撤销复位，避免与上升沿采样竞争。
        RST = 1'b0;                              // 结束复位状态。
        EN = 1'b0;                               // 先暂停，防止下一次发送前误接收数据。

        // ---------- 测试二：输入普通矩阵，中途暂停 ----------

        // 目标矩阵 A = [25 30; 35 40]。
        // 目标矩阵 B = [19 24; 29 34]。
        // 你的设计按列接收，因此发送顺序为 A00、A10、A01、A11、B00、B10、B01、B11。

        send_word(8'd25);                        // 第一次有效接收：保存 A00=25。
        send_word(8'd35);                        // 第二次有效接收：保存 A10=35。

        @(negedge clk);                          // 等待下降沿，准备暂停输入。
        EN = 1'b0;                               // 暂停接收，输入计数器也应该停止。
        data_in = 8'd99;                         // 故意改变输入，检查暂停期间是否会误接收。

        repeat (2) begin                         // 连续观察两个上升沿。
            @(posedge clk);                      // 等待一个暂停期间的上升沿。
            #1;                                  // 等待可能的寄存器更新完成。
            check_matrix(0, 0, 0, 0, "pause");   // 此时还没收齐，C 应保持为零。
        end                                      // 结束两拍暂停检查。

        send_word(8'd30);                        // 恢复输入：应保存 A01=30，而不是跳到其他位置。
        send_word(8'd40);                        // 保存 A11=40。
        send_word(8'd19);                        // 保存 B00=19。
        send_word(8'd29);                        // 保存 B10=29。
        send_word(8'd24);                        // 保存 B01=24。
        send_word(8'd34);                        // 保存 B11=34，此时恰好完成第八次有效接收。

        check_matrix(0, 0, 0, 0,                 // 第八次接收之后，C 仍应为零。
                     "no early calculation");   // 检查没有在最后一次接收时提前更新结果。

        @(posedge clk);                          // EN 仍为 1：下一个上升沿应执行矩阵计算。
        #1;                                      // 等待 C 的非阻塞赋值完成。

        check_matrix(18'd1345, 18'd1620,          // 检查 C00、C01 的正确结果。
                     18'd1825, 18'd2200,          // 检查 C10、C11 的正确结果。
                     "normal multiplication");  // 这次检查也能发现暂停时计数器错误推进的问题。

        // ---------- 测试三：完成后保持结果 ----------

        @(negedge clk);                          // 在下降沿修改外部输入。
        EN = 1'b1;                               // 继续使能，检查完成标志能否阻止重复接收。
        data_in = 8'd99;                         // 改成与 B11 不同的值，尝试暴露误覆盖问题。

        repeat (2) begin                         // 连续观察两个上升沿。
            @(posedge clk);                      // 等待上升沿。
            #1;                                  // 等待寄存器更新。
            check_matrix(18'd1345, 18'd1620,      // 第一行结果不应改变。
                         18'd1825, 18'd2200,      // 第二行结果不应改变。
                         "hold after done");     // 检查计算完成后的保持行为。
        end                                      // 结束保持检查。

        // ---------- 测试四：CLEAR 清除并重新开始 ----------

        @(negedge clk);                          // 在下降沿准备清除信号。
        CLEAR = 1'b1;                            // 请求清除控制状态和结果。
        EN = 1'b1;                               // 同时使能，检查 CLEAR 是否具有更高优先级。

        @(posedge clk);                          // 等待同步清除生效。
        #1;                                      // 等待寄存器更新。

        check_matrix(0, 0, 0, 0,                 // CLEAR 应使四个输出清零。
                     "clear overrides EN");      // 检查 CLEAR 优先于 EN。

        @(negedge clk);                          // 在下降沿撤销清除。
        CLEAR = 1'b0;                            // 允许开始新一轮接收。
        EN = 1'b0;                               // 等待下一次发送，暂不接收数据。

        // ---------- 测试五：所有元素为最大值 255 ----------

        for (k = 0; k < 8; k = k + 1) begin      // 循环八次，填满 A、B 的全部元素。
            send_word(8'd255);                   // 每次发送一个 8 位无符号最大值。
        end                                      // 结束八个元素的发送。

        check_matrix(0, 0, 0, 0,                 // 新一组数据刚收齐，结果应仍为清除后的零。
                     "maximum inputs loaded");   // 检查第二轮也没有提前计算。

        @(posedge clk);                          // EN 仍为 1，在这个沿执行第二轮计算。
        #1;                                      // 等待结果更新。

        // 每个结果都是 255×255 + 255×255 = 130050。
        check_matrix(18'd130050, 18'd130050,      // 检查第一行结果，验证数值范围。
                     18'd130050, 18'd130050,      // 检查第二行结果。
                     "maximum multiplication"); // 检查清除后重启以及最大值运算。

        $display("ALL TESTS PASSED");             // 所有检查都未触发 fatal，才会执行到这里。
        $finish;                                 // 正常结束整个仿真，包括时钟和超时流程。

    end                                          // 结束主测试流程。

    // ==================== 7. 独立的超时保护 ====================

    initial begin                                // 第二个 initial，与主测试流程从 0 时刻并行启动。
        #10000;                                  // 等待 10000ns；正常测试应在此之前结束。
        $fatal(1, "FAIL: simulation timeout");    // 若仍未结束，说明流程可能卡住，报错并终止。
    end                                          // 结束超时保护流程。

endmodule                                        // 结束整个测试模块。