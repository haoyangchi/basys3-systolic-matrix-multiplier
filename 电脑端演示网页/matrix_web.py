import importlib.util
import json
import secrets
import sys
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import serial
from serial.tools import list_ports


# 本程序所在目录。
BASE = Path(__file__).resolve().parent

# 网页服务只监听本机。
PORT = 8765
URL = f"http://127.0.0.1:{PORT}"

# 用于确认操作来自本程序提供的页面。
TOKEN = secrets.token_hex(24)

# 保证同一时间只有一笔串口事务。
LOCK = threading.Lock()

sequence = 1
protocol = None


def check_matrix(matrix, rows, cols, name):
    """检查矩阵尺寸和元素范围。"""
    if not isinstance(matrix, list) or len(matrix) != rows:
        raise ValueError(f"{name} 的行数应为 {rows}")

    for row in matrix:
        if not isinstance(row, list) or len(row) != cols:
            raise ValueError(f"{name} 每行应有 {cols} 个元素")

        if any(
            type(value) is not int or not 0 <= value <= 255
            for value in row
        ):
            raise ValueError(f"{name} 的元素必须是 0～255 的整数")


class Handler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        # 网页服务不需要在终端逐条打印访问记录。
        pass

    def send_data(
        self,
        status,
        data,
        content_type="application/json; charset=utf-8",
    ):
        if isinstance(data, dict):
            data = json.dumps(data, ensure_ascii=False)

        raw = data.encode("utf-8")

        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(raw)

    def local_host(self):
        return self.headers.get("Host") == f"127.0.0.1:{PORT}"

    def do_GET(self):
        """提供网页，以及当前串口列表。"""
        if not self.local_host():
            self.send_data(403, {"error": "请使用本机地址打开页面"})
            return

        if self.path == "/":
            page = (BASE / "matrix_web.html").read_text(
                encoding="utf-8"
            )

            self.send_data(
                200,
                page.replace("__TOKEN__", TOKEN),
                "text/html; charset=utf-8",
            )

        elif self.path == "/api/ports":
            ports = [
                {
                    "device": item.device,
                    "description": item.description,
                }
                for item in list_ports.comports()
            ]

            self.send_data(200, {"ports": ports})

        else:
            self.send_data(404, {"error": "地址不存在"})

    def do_POST(self):
        """处理计算请求和退出请求。"""
        global sequence

        if (
            not self.local_host()
            or self.headers.get("Origin") not in (None, URL)
            or self.headers.get("X-Matrix-Token") != TOKEN
        ):
            self.send_data(
                403,
                {"error": "页面验证失败，请刷新后重试"},
            )
            return

        if self.path not in ("/api/compute", "/api/shutdown"):
            self.send_data(404, {"error": "地址不存在"})
            return

        if not LOCK.acquire(blocking=False):
            self.send_data(
                409,
                {"error": "上一笔请求尚未结束，请稍后再试"},
            )
            return

        try:
            content_type = self.headers.get(
                "Content-Type", ""
            ).split(";")[0]

            if content_type != "application/json":
                raise ValueError("请求格式必须是 JSON")

            length = int(
                self.headers.get("Content-Length", "0")
            )

            if not 0 < length <= 16384:
                raise ValueError("请求长度不正确")

            data = json.loads(self.rfile.read(length))

            if not isinstance(data, dict):
                raise ValueError("请求格式不正确")

            # 退出网页后台服务。
            if self.path == "/api/shutdown":
                self.send_data(200, {"ok": True})

                threading.Thread(
                    target=self.server.shutdown,
                    daemon=True,
                ).start()
                return

            # 读取并检查矩阵尺寸。
            m = data.get("m")
            k = data.get("k")
            n = data.get("n")

            if any(
                type(x) is not int or not 1 <= x <= 4
                for x in (m, k, n)
            ):
                raise ValueError("M、K、N 必须是 1～4 的整数")

            a = data.get("a")
            b = data.get("b")

            check_matrix(a, m, k, "矩阵 A")
            check_matrix(b, k, n, "矩阵 B")

            # 检查所选串口是否仍然存在。
            port = data.get("port")

            available = {
                item.device
                for item in list_ports.comports()
            }

            if not isinstance(port, str) or port not in available:
                raise ValueError(
                    "所选串口不存在，请刷新串口列表"
                )

            seq = sequence
            sequence = (sequence + 1) & 0xFF

            # 直接调用原程序中的打包函数。
            request = protocol.make_request(a, b, seq)

            started = time.perf_counter()

            # 一笔计算期间打开串口，完成后自动关闭。
            with serial.Serial(
                port=port,
                baudrate=115200,
                bytesize=serial.EIGHTBITS,
                parity=serial.PARITY_NONE,
                stopbits=serial.STOPBITS_ONE,
                timeout=0.5,
                write_timeout=0.5,
                xonxoff=False,
                rtscts=False,
                dsrdtr=False,
            ) as connection:
                # 该函数会检查帧头、序号、CRC。
                # 它内部已有重试逻辑，这里不额外叠加重试。
                full_result = protocol.exchange(
                    connection,
                    request,
                    seq,
                )

            elapsed = round(
                (time.perf_counter() - started) * 1000,
                1,
            )

            # FPGA 返回固定 4×4，按用户选择的尺寸取出结果。
            result = [
                row[:n]
                for row in full_result[:m]
            ]

            # 电脑独立计算参考值，只用于检查 FPGA 结果。
            reference = [
                [
                    sum(
                        a[i][t] * b[t][j]
                        for t in range(k)
                    )
                    for j in range(n)
                ]
                for i in range(m)
            ]

            self.send_data(
                200,
                {
                    "result": result,
                    "reference": reference,
                    "verified": result == reference,
                    "seq": seq,
                    "elapsed_ms": elapsed,
                    "request_bytes": len(request),
                    "response_bytes": 52,
                },
            )

        except (ValueError, TypeError) as error:
            self.send_data(
                400,
                {"error": str(error)},
            )

        except (
            serial.SerialException,
            OSError,
            RuntimeError,
        ) as error:
            self.send_data(
                502,
                {
                    "error": (
                        f"{error}。"
                        "请检查板卡供电、下载程序和串口占用。"
                    )
                },
            )

        finally:
            LOCK.release()


def main():
    global protocol

    if not (BASE / "matrix_web.html").is_file():
        raise RuntimeError(
            "请把 matrix_web.html 放在本程序旁边"
        )

    source = BASE / "import time.py"

    if not source.is_file():
        raise RuntimeError(
            "请把本程序放到原有 import time.py 所在目录"
        )

    # 按文件路径加载原来的 Python 程序。
    # 原程序有 __main__ 判断，因此不会运行终端输入流程。
    sys.dont_write_bytecode = True

    spec = importlib.util.spec_from_file_location(
        "fpga_protocol",
        source,
    )

    protocol = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(protocol)

    if protocol.crc8(b"123456789") != 0xF4:
        raise RuntimeError("CRC 算法自检失败")

    server = ThreadingHTTPServer(
        ("127.0.0.1", PORT),
        Handler,
    )

    try:
        webbrowser.open(URL)
        server.serve_forever(poll_interval=0.2)

    finally:
        server.server_close()


if __name__ == "__main__":
    try:
        main()

    except Exception as error:
        # 使用无终端启动方式时，启动失败也能看到提示。
        import ctypes

        ctypes.windll.user32.MessageBoxW(
            None,
            (
                f"网页服务启动失败：{error}\n\n"
                "如果端口已被占用，"
                "请先退出上一次启动的网页服务。"
            ),
            "Basys 3 矩阵计算台",
            0x10,
        )