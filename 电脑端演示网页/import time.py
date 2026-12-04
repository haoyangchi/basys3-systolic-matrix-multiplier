import time
import serial

PORT = "COM10"
BAUD = 115200


def crc8(data):
    """与 FPGA 中的 crc8_next 使用相同算法。"""
    crc = 0
    for byte in data:
        crc ^= byte
        for _ in range(8):
            if crc & 0x80:
                crc = ((crc << 1) ^ 0x07) & 0xFF
            else:
                crc = (crc << 1) & 0xFF
    return crc


def read_numbers(prompt, count, low, high):
    """读取一行整数；数量或范围不对时重新输入。"""
    while True:
        try:
            values = list(map(int, input(prompt).replace(",", " ").split()))
        except ValueError:
            print("请输入整数，用空格分隔。")
            continue
        if len(values) == count and all(low <= x <= high for x in values):
            return values
        print(f"需要 {count} 个整数，每个在 {low}～{high} 之间。")


def read_matrix(name, rows, cols):
    print(f"输入矩阵 {name}，共 {rows} 行，每行 {cols} 个数：")
    matrix = []
    for i in range(rows):
        matrix.append(read_numbers(f"  第 {i + 1} 行：", cols, 0, 255))
    return matrix


def make_request(a, b, seq):
    # 小矩阵自动补零，按列打包成固定的 4×4。
    body = bytearray([seq])
    for matrix in (a, b):
        for col in range(4):
            for row in range(4):
                if row < len(matrix) and col < len(matrix[0]):
                    body.append(matrix[row][col])
                else:
                    body.append(0)
    return b"\xA5\x5A" + bytes(body) + bytes([crc8(body)])


def decode_response(frame, seq):
    if len(frame) != 52:
        raise ValueError(f"应收 52 字节，实际收到 {len(frame)} 字节")
    if frame[:2] != b"\x5A\xA5":
        raise ValueError("响应帧头不正确")
    if frame[2] != seq:
        raise ValueError("响应序号与本次请求不一致")
    if crc8(frame[2:-1]) != frame[-1]:
        raise ValueError("响应 CRC 校验失败")

    result = [[0] * 4 for _ in range(4)]
    for col in range(4):
        for row in range(4):
            offset = 3 + 3 * (4 * col + row)
            value = int.from_bytes(frame[offset:offset + 3], "little")
            if value > 0x3FFFF:
                raise ValueError("返回数据超出了 18 位范围")
            result[row][col] = value
    return result


def exchange(ser, request, seq):
    # 最多尝试两次。重发时使用相同矩阵、相同序号。
    for attempt in range(2):
        # 留出超过 FPGA 50ms 收包超时的空闲，再清掉旧回复。
        time.sleep(0.06)
        ser.reset_input_buffer()

        deadline = time.monotonic() + 0.5
        if ser.write(request) != len(request):
            raise RuntimeError("请求没有完整发送")
        ser.timeout = max(0.0, deadline - time.monotonic())
        response = ser.read(52)

        try:
            return decode_response(response, seq)
        except ValueError as error:
            if attempt == 1:
                raise RuntimeError(f"通信失败：{error}") from error
            print(f"第一次通信未通过：{error}；重试一次。")


def show_matrix(title, matrix):
    print(title)
    for row in matrix:
        print("  " + " ".join(f"{value:8d}" for value in row))


def main():
    # 已知 CRC 测试值；只检查软件算法，不代表 FPGA 通信通过。
    if crc8(b"123456789") != 0xF4:
        raise RuntimeError("CRC 算法自检失败")

    print("Basys 3 矩阵计算：尺寸 1～4，元素为整数 0～255。")
    port = input(f"串口号（直接回车使用 {PORT}）：").strip() or PORT

    with serial.Serial(
        port=port,
        baudrate=BAUD,
        bytesize=serial.EIGHTBITS,
        parity=serial.PARITY_NONE,
        stopbits=serial.STOPBITS_ONE,
        timeout=0.5,
        write_timeout=0.5,
        xonxoff=False,
        rtscts=False,
        dsrdtr=False,
    ) as ser:
        print(f"已打开 {port}，115200，8N1。")
        seq = 1

        while True:
            print("\nA 的尺寸是 M×K，B 的尺寸是 K×N。")
            m, k, n = read_numbers("输入 M K N：", 3, 1, 4)
            a = read_matrix("A", m, k)
            b = read_matrix("B", k, n)

            request = make_request(a, b, seq)
            print(f"发送请求 #{seq}，共 {len(request)} 字节……")
            full_result = exchange(ser, request, seq)
            result = [row[:n] for row in full_result[:m]]
            show_matrix("FPGA 实际返回的结果：", result)

            # 电脑独立计算参考值，只用于核对 FPGA 的返回结果。
            reference = [[0] * n for _ in range(m)]
            for i in range(m):
                for j in range(n):
                    for t in range(k):
                        reference[i][j] += a[i][t] * b[t][j]

            if result != reference:
                show_matrix("电脑计算的参考值：", reference)
                raise RuntimeError("通信校验通过，但矩阵结果不一致")

            print("PASS：帧头、序号、CRC 和矩阵结果均通过检查。")
            seq = (seq + 1) & 0xFF
            if input("继续计算？输入 y 继续，其余输入退出：").strip().lower() != "y":
                break


if __name__ == "__main__":
    try:
        main()
    except (serial.SerialException, RuntimeError) as error:
        print(f"错误：{error}")
        print("请保留错误信息，检查板卡供电、配置和串口占用。")
        raise SystemExit(1)
    except (KeyboardInterrupt, EOFError):
        print("\n已退出。")