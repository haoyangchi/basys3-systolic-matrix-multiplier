# Basys 3 脉动阵列矩阵计算系统

基于 Digilent Basys 3 的 `4×4` 脉动阵列矩阵乘法项目，完成“电脑网页输入矩阵 → USB-UART 下发 → FPGA 计算 → 结果回传与校验”的完整流程，并通过板载 LED 和四位数码管显示状态。

项目另附一个离线原理演示网页，用于逐拍观察数据在 PE 阵列中的流动。原理演示与真实 FPGA 计算台是两个独立入口。

## 功能与环境

- FPGA：Artix-7 `xc7a35tcpg236-1`，Basys 3 板载 100 MHz 时钟。
- 工具：当前工程使用 Vivado 2019.1；设计语言为 SystemVerilog。
- 矩阵：`A(M×K) × B(K×N)`，`M、K、N` 均为 1～4。
- 输入元素：0～255 的无符号整数；结果宽度为 18 位。
- 小矩阵与非方阵：电脑端补零为 `4×4`，返回后截取有效结果区域。
- 通信：115200 bit/s、8N1，通过板载 USB-UART 连接电脑。
- 电脑端：Python + pySerial，本地网页服务监听 `http://127.0.0.1:8765`。

## 目录

| 路径 | 内容 |
| --- | --- |
| `project_two_two_multiplying_unit.xpr` | Vivado 工程入口 |
| `project_two_two_multiplying_unit.srcs/sources_1/new/` | PE、阵列、供数、UART、控制器和显示模块 |
| `project_two_two_multiplying_unit.srcs/sim_1/new/` | 仿真代码与早期学习文件 |
| `project_two_two_multiplying_unit.srcs/constrs_1/new/basys3_matrix.xdc` | Basys 3 引脚及时钟约束 |
| `project_two_two_multiplying_unit.runs/impl_1/` | 保留的最终比特流及资源、时序、DRC 报告 |
| [电脑端演示网页](电脑端演示网页/) | 真实 FPGA 矩阵计算台 |
| [脉动阵列实验室-PulseLab](脉动阵列实验室-PulseLab/) | 离线逐拍原理演示 |
| [项目报告](项目报告/) | LaTeX 源码、已有 PDF 和编译说明 |

Git 忽略 Vivado 缓存、仿真运行产物、工具日志、LaTeX 中间文件和本地部署设置；这些文件仍保留在本地。最终 `.bit` 及选定的实现报告被显式保留。

## 运行真实 FPGA 计算台

1. 用支持数据传输的 USB 线连接 Basys 3 并上电。
2. 在 Vivado 中打开 `.xpr` 工程，进入 Hardware Manager，连接开发板。
3. 将 `project_two_two_multiplying_unit.runs/impl_1/matrix_uart_top.bit` 下载到对应器件。需要重新构建时，设计顶层为 `matrix_uart_top`，先运行综合、实现和 Generate Bitstream。
4. 电脑安装 Python 和 pySerial。在 PowerShell 中可按实际 Python 安装路径运行：

   ```powershell
   python -m pip install pyserial
   ```

5. 在 `电脑端演示网页` 目录中启动服务：

   ```powershell
   python -E matrix_web.py
   ```

   本项目还提供 `启动文件.bat`，当前固定使用原开发电脑的 `D:\Tools\Python314\pythonw.exe`。在其他电脑双击运行前，应将该路径改为实际的 Python 安装路径。四个程序文件必须放在同一目录，网页仍依赖 `import time.py` 中的协议函数。

6. 在网页中选择实际串口，输入矩阵尺寸和数据，点击“发送并计算”。页面显示 FPGA 回传矩阵，并与电脑独立计算的参考值比较。
7. 使用结束后点击网页上的“退出程序”。只关闭浏览器标签页不会结束后台服务；同一串口不要同时被终端版和网页版占用。

当前使用 JTAG 下载到 FPGA，板卡断电后需重新下载配置。

## 计算与显示逻辑

16 个 PE 组成 `4×4` 阵列。A 沿行向右传播，B 沿列向下传播，每个 PE 对应一个固定输出元素。阵列边界保留四路 `ain` 和四路 `bin`，由硬件供数模块生成错拍输入。

在 `EN=1` 且无停顿时，以核心接受 `start` 的上升沿记为 E0：

- E0：清零 PE，进入忙状态。
- E1～E7：边界错拍供数。
- E1～E10：PE 乘加与内部传递，E8～E10 的边界输入为零。
- E11：锁存结果，`busy` 拉低，`done` 拉高一拍。

E0 到 E11 为 11 个时钟周期，即 100 MHz 下的 110 ns。这是核心计算延迟，不包括串口传输和电脑端处理时间。

数码管记录实际事件：`---- → 1--- → 12-- → 123- → 1234`，依次对应完整请求帧头、CRC 通过并启动、核心完成、最后回复字节发送完成。最终记录保持到新任务或复位。

| LED | 含义 |
| --- | --- |
| LED0 | 复位已释放 |
| LED1 | 核心正在计算或 UART 正在发送字节，不含接收阶段 |
| LED2 | 记录核心计算已完成 |
| LED3 | 记录接收帧错误、帧内超时或 CRC 失败 |

LED2、LED3 在复位或下一次请求 CRC 通过时清零。

## 仿真与现有验证

在 Vivado 中使用本工程的文件集合，仿真顶层为 `four_on_four_multiplier_tb`。该 testbench 测试 `matrix_compute_top`，包含连续运行的单位矩阵、全 255 输入和零矩阵用例。

目录中保留了早期 `2×2` 学习代码，以及未被 `.xpr` 引用的空壳文件。请通过 `.xpr` 选择已配置的文件集合，不要将所有 `.sv` 通配编译，以免引入同名模块。

已有验证记录：

- 核心三组连续仿真及 E0～E12 握手检查通过。
- 2026-12-03 的实现报告：1843 LUT、1220 寄存器、20 IOB，DSP 与 BRAM 使用量均为 0。
- 100 MHz 时序约束满足，WNS `+0.136 ns`，WHS `+0.131 ns`；最终比特流生成成功。
- 项目作者已确认实际网页收到 FPGA 返回矩阵、校验通过，板上数码管最终显示 `1234`。
- 电脑端文件归类后，服务启动、页面加载、串口列表及退出流程检查通过；该整理检查没有重复执行上板矩阵运算。

报告说明中引用的 `../work/clear-interface-cleanup-20261203/simulation-core.log` 是原开发工作区的历史检查记录，不在此仓库内。仓库保留可复现的 testbench 和上述最终实现报告。

## 离线原理演示

打开 `脉动阵列实验室-PulseLab/打开脉动阵列实验室.html` 即可使用，不需要连接开发板。页面支持开始、暂停、复位、半拍单步和演示周期调整。

修改该演示源码后，可在其目录中运行：

```powershell
node tests/heartbeat.test.cjs
node scripts/build-offline.mjs
```

旧 `releases/` 压缩包是重复历史产物，没有纳入版本控制；当前网页及其源码均已保留。

## 报告与完成分工

报告以 `项目报告/Basys3_matrix_report.tex` 为最新可编辑版本，已包含 LED 说明。现有 PDF 是此前导出版本，尚未同步该补充；需要提交最新 PDF 时，可按同目录说明使用 XeLaTeX 重新编译。

计算部分由项目作者主要编写与调试，包括 PE 乘加、阵列连接、错拍供数和计算控制；AI 提供原理解释、检查和排错支持。UART、通信控制与协议、Python、网页、配套显示及部分测试和报告由 AI 辅助完成，作者负责接口接入、运行核对及上板验证。

当前系统面向小规模无符号整数矩阵，尚未实现更大矩阵分块或浮点计算，也未进行相对电脑软件的整体性能优势测量。
