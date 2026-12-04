# 基于 Basys 3 的 4×4 脉动阵列矩阵乘法器

一个从 RTL 设计、仿真、FPGA 实现到电脑网页交互的数字系统课程项目：在电脑输入矩阵，经 USB-UART 送入 Basys 3 的 **4×4 脉动阵列**计算，再将硬件结果传回网页显示和校验。板载 LED 和四位数码管记录运行状态。

- **助教快速查看**：[项目报告 PDF](项目报告/Basys3_matrix_report.pdf) · [设计源码](project_four_four_multiplying_unit.srcs/sources_1/new/) · [核心 testbench](project_four_four_multiplying_unit.srcs/sim_1/new/four_on_four_multiplier_tb.sv) · [实现报告与比特流](project_four_four_multiplying_unit.runs/impl_1/)
- **真实 FPGA 演示**：[电脑端演示网页](电脑端演示网页/)；需要开发板、下载比特流并启动 Python 服务。
- **原理演示**：[脉动阵列实验室](脉动阵列实验室-PulseLab/)；下载后双击其中的单文件 HTML，可离线观察逐拍数据流，不需要开发板。

> 计算核心主要由项目作者编写和调试；通信、电脑端界面、配套显示及文档等由 AI 辅助完成，具体分工见文末。网页中展示的 FPGA 结果来自串口回复，电脑计算的参考值只用于核对。

## 功能与适用范围

| 项目 | 当前实现 |
| --- | --- |
| 开发板 / 器件 | Digilent Basys 3 / Artix-7 `xc7a35tcpg236-1` |
| 硬件环境 | Vivado 2019.1、SystemVerilog、板载 100 MHz 时钟 |
| 支持尺寸 | `A(M×K) × B(K×N)`，`M、K、N` 均为 1～4，支持非方阵 |
| 数据范围 | 输入为 0～255 的无符号整数；每个输出为 18 位无符号整数 |
| 小矩阵处理 | 电脑端补零到 4×4；FPGA 固定完成 4×4 运算，电脑端截取有效结果 |
| 数据通道 | 板载 USB-UART，115200 bit/s、8 数据位、无校验、1 停止位 |
| 电脑端环境 | 已在 Windows、Python 3.14、pySerial 3.5 上运行；其他环境未做完整实测 |
| 本地网页地址 | `http://127.0.0.1:8765`，由 Python 服务提供 |

最大结果为 `4 × 255 × 255 = 260100`，可由 18 位完整表示。当前不支持负数、浮点数或大于 4 的矩阵维度。

## 获取项目

```bash
git clone https://github.com/haoyangchi/basys3-systolic-matrix-multiplier.git
cd basys3-systolic-matrix-multiplier
```

也可以在 GitHub 点击 **Code → Download ZIP** 后完整解压。本仓库为公开仓库，查看和克隆无需加入协作者。

当前 Vivado 工程名为 `project_four_four_multiplying_unit`，对应 4×4 计算阵列；板级顶层为 `matrix_uart_top`。目录中另外保留早期 2×2 学习模块，它们不属于当前上板顶层。

## 目录结构

```text
.
├── README.md                          # 项目总览与复现说明
├── .gitignore                         # 排除工具缓存、日志等生成文件
├── project_four_four_multiplying_unit.xpr # Vivado 工程入口
├── project_four_four_multiplying_unit.srcs/
│   ├── sources_1/new/
│   │   ├── PE_unit.sv                 # 单个 PE：数据转发和乘加
│   │   ├── four_on_four_multiplier.sv # 16 个 PE、拍计数与 start/busy/done
│   │   ├── matrix_feeder.sv           # 四路 A、四路 B 的硬件错拍供数
│   │   ├── matrix_compute_top.sv      # 供数模块与计算阵列的连接
│   │   ├── uart_rx.sv                 # 串口位流转为接收字节
│   │   ├── uart_tx.sv                 # 待发字节转为串口位流
│   │   ├── matrix_uart_controller.sv  # 复位、收帧、CRC、启动、回传及事件记录
│   │   ├── matrix_progress_display.sv # 四位数码管扫描与事件显示
│   │   ├── matrix_uart_top.sv         # 上板顶层，连接通信、计算和显示
│   │   └── two_two_multiplying_unit2.sv # 早期 2×2 学习代码
│   ├── sim_1/new/
│   │   └── four_on_four_multiplier_tb.sv # 当前计算核心测试；另保留早期文件
│   └── constrs_1/new/basys3_matrix.xdc # 时钟、UART、按钮、LED 和数码管约束
├── project_four_four_multiplying_unit.runs/impl_1/
│   ├── matrix_uart_top.bit           # 可直接下载到 Basys 3 的最终配置
│   └── *.rpt                         # 选定的资源、时序、DRC 和布线报告
├── 电脑端演示网页/
│   ├── matrix_web.py                 # 本地 HTTP 服务与串口调用
│   ├── matrix_web.html               # 矩阵输入、结果和校验界面
│   ├── import time.py                # 终端程序及网页复用的协议函数
│   ├── requirements.txt              # Python 依赖
│   ├── 启动文件.bat                  # Windows 双击启动入口
│   └── 使用说明.txt
├── 脉动阵列实验室-PulseLab/
│   ├── 打开脉动阵列实验室.html       # 可单独复制、离线运行的原理演示
│   ├── dist/                         # 演示的 HTML / CSS / JavaScript 源文件
│   ├── scripts/                      # 重新打包单文件网页
│   ├── tests/                        # 逐拍模型与搏动顺序测试
│   └── docs/                         # 演示截图
└── 项目报告/
    ├── Basys3_matrix_report.pdf       # 可阅读和提交的报告
    ├── Basys3_matrix_report.tex       # 报告的可编辑 LaTeX 源码
    └── 阅读与编译说明.txt
```

目录树省略了部分早期学习文件和波形配置。Git 不包含 Vivado 缓存、仿真运行产物、工具日志、LaTeX 中间文件和旧版重复压缩包；最终 `.bit` 和四份实现 `.rpt` 被显式保留。

## 快速运行：电脑输入 → FPGA 计算 → 网页结果

### 1. 准备开发板并下载程序

1. 使用支持数据传输的 **Micro-USB 数据线**连接 Basys 3 的 USB 编程/UART 接口与电脑，并给板卡上电。
2. 在 Vivado 中打开仓库根目录的 `project_four_four_multiplying_unit.xpr`。
3. 打开 **Hardware Manager → Open Target → Auto Connect**，找到对应 Artix-7 器件。
4. 选择 **Program Device**，指定仓库中的 `project_four_four_multiplying_unit.runs/impl_1/matrix_uart_top.bit` 并下载。
5. 下载结束、复位释放后，LED0 点亮，数码管处于 `----`。中央按钮 `btnC` 用于复位。

当前采用 JTAG 配置；断电后需要重新下载 `.bit`。此流程没有将配置烧写到板载 Flash。

### 2. 安装电脑端依赖并启动

在仓库根目录打开 PowerShell，使用同一个 Python 解释器安装依赖和启动程序：

```powershell
python -E -m pip install -r "电脑端演示网页/requirements.txt"
python -E "电脑端演示网页/matrix_web.py"
```

如果电脑使用 Python Launcher，可将两条命令中的 `python` 改为 `py -3`。`-E` 用于避免 Vivado 等工具设置的 Python 环境变量干扰系统 Python。

也可以按[电脑端使用说明](电脑端演示网页/使用说明.txt)配置后双击 `启动文件.bat`，无需一直显示终端窗口。

浏览器会打开 `http://127.0.0.1:8765`。**不要直接双击 `matrix_web.html` 来运行真实硬件计算台**，它需要 Python 服务处理串口。`matrix_web.py`、`matrix_web.html` 和 `import time.py` 必须保留在同一目录。

### 3. 发送一组容易核对的非方阵

在网页中选择开发板实际对应的串口，输入 `M=2、K=3、N=2`：

```text
A = [ 1  2  3 ]       B = [  7   8 ]
    [ 4  5  6 ]           [  9  10 ]
                          [ 11  12 ]

预期 C = [  58   64 ]
         [ 139  154 ]
```

点击“发送并计算”。正常完成时，网页显示 FPGA 返回的 `2×2` 矩阵、校验通过，板上数码管最终记录为 `1234`。可继续发送下一组矩阵，无需每次手动复位。

此例给出用于复现的数学预期值；不将本次仓库整理视为又一次实物上板测试。

### 4. 正常退出

点击网页上的“退出程序”，结束本地服务，再关闭浏览器。仅关闭标签页不会结束后台服务。不要让旧终端程序和网页程序同时占用同一个串口。

## 系统结构与数据流

```mermaid
flowchart LR
    UI[电脑网页输入] --> HOST[Python 校验尺寸、补零、组帧]
    HOST -->|USB-UART 请求| RX[UART 接收器]
    RX --> CTRL[控制器：校验与矩阵缓存]
    CTRL -->|start| CORE[供数模块 + 4×4 PE 阵列]
    CORE -->|done 与结果| CTRL
    CTRL --> TX[UART 发送器]
    TX -->|USB-UART 回复| RESULT[电脑解码、核对、显示]
    CTRL --> DISPLAY[LED 与四位数码管事件记录]
```

`matrix_uart_top` 是实体引脚层；`matrix_compute_top` 是内部计算层。四路 `ain`、四路 `bin` 都是 FPGA 内部总线，由 feeder 接到阵列，不需要作为 64 条独立数据引脚接到电脑。

16 个 PE 分别负责一个固定的输出元素。A 沿行向右传播，B 沿列向下传播；每个有效计算沿执行乘加并将输入转发给相邻 PE。

### 核心拍序

在 `EN=1` 且无停顿时，以核心接受 `start` 的上升沿记为 E0：

| 时钟沿 | 动作 |
| --- | --- |
| E0 | 接受新任务，清零 PE 累加与转发寄存器，`busy` 拉高 |
| E1～E7 | feeder 在四路 A、四路 B 边界执行错拍供数 |
| E1～E10 | 阵列乘加与内部传递；E8～E10 边界送零，内部有效数据继续传播 |
| E11 | 将累加结果锁存到输出，`busy=0`，`done=1` |
| E12 | `done` 回到 0，已锁存的结果保持 |

E0 到 E11 为 **11 个时钟周期，即 100 MHz 下的 110 ns**。这只是核心延迟，不包括收帧、回传和电脑处理。网页显示的通信耗时不能当作这 110 ns。

完成后输入缓存和结果不要求立即清零；下一笔有效请求覆盖输入，新 `start` 清理 PE 状态，再开始计算。

### 串口帧格式

| 方向 | 帧内容 | 总长度 |
| --- | --- | --- |
| 电脑 → FPGA | `A5 5A` + 1 字节序号 + A 的 16 字节 + B 的 16 字节 + 1 字节 CRC | 36 字节 |
| FPGA → 电脑 | `5A A5` + 相同序号 + 16 个结果（每项 3 字节）+ 1 字节 CRC | 52 字节 |

- A、B 和结果都按**列优先**顺序传输；网页输入仍按通常的行列显示。
- 18 位结果用 3 字节传输，低字节在前，第三字节只使用最低 2 位。
- CRC-8 多项式为 `0x07`，初值为 0；计算覆盖“序号 + 数据”，不包含两字节帧头。算法见 `import time.py` 与 `matrix_uart_controller.sv`。
- 尺寸 M、K、N 不单独发送给硬件：电脑先完成补零，硬件始终处理固定 4×4 数据。
- 同一时刻处理一笔请求，收到结果后再开始下一笔。电脑检查帧头、序号、CRC、结果范围，并与独立参考矩阵比较；通信失败时报告错误，不用参考值冒充 FPGA 结果。

## 板载显示

数码管从左到右记录真实发生的事件，不是人为延时播放计算阶段。中间事件可能发生得很快，最终记录会保留。

| 显示 | 已记录的事件 |
| --- | --- |
| `----` | 复位释放，尚未收到完整新帧头 |
| `1---` | 收到完整请求帧头 `A5 5A` |
| `12--` | 请求 CRC 正确，已发出核心启动信号 |
| `123-` | 控制器观察到核心 `done` |
| `1234` | 最后一个回复字节发送完成 |

复位时显示关闭；复位释放后恢复 `----`。新请求完整帧头到达时，记录重新从 `1---` 开始。数码管每 1 ms 换一位，四位刷新一轮为 4 ms。

| LED | 含义 |
| --- | --- |
| LED0 | 复位已释放，不代表所有功能均已通过检查 |
| LED1 | 核心正在计算或 UART 正在发送字节；不含接收阶段，字节间可能熄灭 |
| LED2 | 锁存“核心计算已完成”，不等同于整个回复已发完 |
| LED3 | 锁存接收停止位错误、帧内超时或 CRC 失败 |

LED2、LED3 在复位或下一次请求 CRC 通过时清零。板上 `1234` 表示发送完成，电脑端的接收与校验状态仍应以网页显示为准。

## 重新构建与仿真

打开 `.xpr` 后检查：

- 器件：`xc7a35tcpg236-1`。
- 设计顶层：`matrix_uart_top`。
- 仿真顶层：`four_on_four_multiplier_tb`。
- 约束文件：`basys3_matrix.xdc`，100 MHz，即 10 ns 周期。

修改 RTL 后依次执行 **Run Synthesis → Run Implementation → Generate Bitstream**，再下载新比特流。只完成 Implementation 还没有将程序下载到开发板。

核心仿真选择 **Run Simulation → Run Behavioral Simulation**。testbench 实例化 `matrix_compute_top`，连续检查 A×单位矩阵、全 255×全 255、零矩阵×全 255，以及 E0～E12 的握手。成功结束时可看到：

```text
PASS: all 3 matrix tests and E0-E12 handshakes
```

该 testbench 的覆盖范围是计算核心，不是整个 UART 引脚级系统。仓库中保留了早期 2×2 学习代码和未被 `.xpr` 引用的空壳文件，其中存在同名模块；**通过 `.xpr` 的已配置文件集合构建，不要把所有 `.sv` 通配编译**。

### 已有验证与实现结果

| 项目 | 证据与结果 |
| --- | --- |
| 核心仿真 | 三组连续矩阵及 E0～E12 握手检查通过 |
| 资源（2026-12-03） | 1843 LUT、1220 寄存器、20 IOB；DSP 与 BRAM 使用量均为 0 |
| 100 MHz 时序 | WNS `+0.136 ns`、WHS `+0.131 ns`，满足约束 |
| 实现交付物 | 最终比特流及资源、时序、DRC、布线报告随仓库提供 |
| 实物验证 | 项目作者已确认网页收到 FPGA 回传结果、校验通过，数码管显示 `1234` |

资源和时序数据来自仓库保留的[实现报告](project_four_four_multiplying_unit.runs/impl_1/)，对应当时的实现结果。此次仓库整理改善说明、启动入口和报告交付，不声称重新完成了硬件实测或重新综合。

## 离线原理演示

下载仓库后，双击 `脉动阵列实验室-PulseLab/打开脉动阵列实验室.html`。它展示时钟跳变、A/B 数据传递、PE 搏动和局部累加值，支持开始、暂停、复位、半拍单步和演示周期调整。

这是 JavaScript 教学模型；它的计算用于原理展示，不是从开发板读取的数据。无需 Python、串口或 FPGA。仅修改该演示源码时需要 Node.js，在其目录运行：

```powershell
node tests/heartbeat.test.cjs
node scripts/build-offline.mjs
```

第一条检查已有测试，第二条从 `dist/` 重新生成单文件网页。详见[演示说明](脉动阵列实验室-PulseLab/README.md)。

## 常见问题

| 现象 | 检查方法 |
| --- | --- |
| `No module named serial` | 用启动服务的同一个 Python 执行依赖安装；包名是 `pyserial`，导入名是 `serial` |
| 网页服务启动失败、端口被占用 | 先退出上一次服务；只关闭浏览器标签页不会释放 8765 端口 |
| 串口“拒绝访问” | 退出仍占用串口的终端版、串口助手等程序；确认当前串口号，不固定假设为 COM10 |
| 无回复或超时 | 检查供电、USB 数据线、串口选择、115200 波特率，以及是否下载了当前 `.bit` |
| 网页与 Python 无法找到彼此 | 保持三个程序文件在同一目录，并完整解压仓库 |
| 断电后无法计算 | JTAG 下载的配置不掉电保存，需要重新 Program Device |
| LED3 点亮或停留在中间进度 | 查看网页具体错误，检查数据帧/串口；必要时按中央按钮复位后重试 |

## 报告、构建过程与分工

[报告 PDF](项目报告/Basys3_matrix_report.pdf)与[LaTeX 源码](项目报告/Basys3_matrix_report.tex)包含系统原理、通信流程、LED/数码管、实现结果与分工；[编译说明](项目报告/阅读与编译说明.txt)介绍 XeLaTeX 的使用。

项目逐步从 2×2 运算与 testbench 开始，扩展到 4×4 PE 阵列；随后加入 start/busy/done 控制和硬件错拍供数，将仿真输入搬入可综合设计，再完成 UART 收发与帧控制、电脑端收发、上板闭环、事件显示和网页交互。

- **项目作者主要完成**：计算部分的代码编写和调试，包括 PE 乘加、阵列连接、错拍供数和计算控制；整体接口接入、运行核对与开发板实测。
- **AI 辅助完成**：原理解释、代码检查和排错；UART、通信控制与协议、Python、网页、配套显示及部分测试、报告和仓库整理。

当前定位为小规模无符号整数矩阵计算与数字系统教学项目，尚未实现大矩阵分块、浮点运算或连续流水接收，也未测量相对电脑软件的整体性能优势。
