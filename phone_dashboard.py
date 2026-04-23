from __future__ import annotations

import json
import os
import subprocess
import sys
import threading
import time
import webbrowser
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse


ROOT = Path(__file__).resolve().parent
WEB_ROOT = ROOT / "phone_dashboard_web"


def resolve_tools_root() -> Path:
    env_path = os.environ.get("PHONE_TOOLS_ROOT", "").strip()
    candidates: list[Path] = []
    if env_path:
        candidates.append(Path(env_path))
    candidates.append(Path(r"D:\AndroidTools"))
    candidates.append(ROOT / "android_tools")

    for base in candidates:
        if (base / "platform-tools" / "adb.exe").exists():
            return base.resolve()

    if env_path:
        return Path(env_path).resolve()
    return (ROOT / "android_tools").resolve()


TOOLS_ROOT = resolve_tools_root()
LOG_ROOT = ROOT / "runtime_logs"
ADB = TOOLS_ROOT / "platform-tools" / "adb.exe"
STOP_SCRIPT = TOOLS_ROOT / "stop-phone-automations.ps1"
HOST = "127.0.0.1"
PORT = 8765

TOOLS = {
    "douyin": {
        "label": "抖音刷视频",
        "detail": "打开抖音并按随机停留时间持续上滑刷视频。",
        "type": "powershell",
        "path": TOOLS_ROOT / "douyin-auto-swipe.ps1",
        "options": [
            {"name": "MinIntervalSeconds", "label": "最短停留(秒)", "type": "number", "min": 1, "max": 600, "step": 1, "default": 20},
            {"name": "MaxIntervalSeconds", "label": "最长停留(秒)", "type": "number", "min": 1, "max": 900, "step": 1, "default": 120},
            {"name": "SwipeDurationMs", "label": "滑动时长(ms)", "type": "number", "min": 120, "max": 1200, "step": 10, "default": 180},
            {"name": "Count", "label": "刷视频次数(0=无限)", "type": "number", "min": 0, "max": 100000, "step": 1, "default": 0},
        ],
        "min_max_pairs": [("MinIntervalSeconds", "MaxIntervalSeconds", "最短停留", "最长停留")],
    },
    "xhs_video": {
        "label": "小红书视频流",
        "detail": "打开小红书，切到视频流后按随机节奏刷视频。",
        "type": "powershell",
        "path": TOOLS_ROOT / "xiaohongshu-auto-swipe.ps1",
        "options": [
            {"name": "MinIntervalSeconds", "label": "最短停留(秒)", "type": "number", "min": 1, "max": 600, "step": 1, "default": 20},
            {"name": "MaxIntervalSeconds", "label": "最长停留(秒)", "type": "number", "min": 1, "max": 900, "step": 1, "default": 120},
            {"name": "SwipeDurationMs", "label": "滑动时长(ms)", "type": "number", "min": 120, "max": 1200, "step": 10, "default": 180},
            {"name": "Count", "label": "刷视频次数(0=无限)", "type": "number", "min": 0, "max": 100000, "step": 1, "default": 0},
        ],
        "min_max_pairs": [("MinIntervalSeconds", "MaxIntervalSeconds", "最短停留", "最长停留")],
    },
    "xhs_recommend": {
        "label": "小红书推荐页",
        "detail": "在发现页推荐流中随机点开卡片、返回、下滑并按周期刷新。",
        "type": "powershell",
        "path": TOOLS_ROOT / "xiaohongshu-recommend-browse.ps1",
        "options": [
            {"name": "MinWatchSeconds", "label": "最短观看(秒)", "type": "number", "min": 1, "max": 120, "step": 1, "default": 4},
            {"name": "MaxWatchSeconds", "label": "最长观看(秒)", "type": "number", "min": 1, "max": 180, "step": 1, "default": 10},
            {"name": "MinCardsPerScreen", "label": "每屏最少点开数", "type": "number", "min": 1, "max": 6, "step": 1, "default": 2},
            {"name": "MaxCardsPerScreen", "label": "每屏最多点开数", "type": "number", "min": 1, "max": 8, "step": 1, "default": 3},
            {"name": "RefreshCycleScreens", "label": "下滑几屏后刷新", "type": "number", "min": 1, "max": 20, "step": 1, "default": 5},
            {"name": "MaxFeedScreens", "label": "总屏数上限(0=无限)", "type": "number", "min": 0, "max": 100000, "step": 1, "default": 0},
        ],
        "min_max_pairs": [
            ("MinWatchSeconds", "MaxWatchSeconds", "最短观看", "最长观看"),
            ("MinCardsPerScreen", "MaxCardsPerScreen", "每屏最少点开数", "每屏最多点开数"),
        ],
    },
    "kuaishou": {
        "label": "快手刷视频",
        "detail": "打开快手并切到底部精选页，然后按随机停留时间刷视频。",
        "type": "powershell",
        "path": TOOLS_ROOT / "kuaishou-auto-swipe.ps1",
        "options": [
            {"name": "MinIntervalSeconds", "label": "最短停留(秒)", "type": "number", "min": 1, "max": 600, "step": 1, "default": 20},
            {"name": "MaxIntervalSeconds", "label": "最长停留(秒)", "type": "number", "min": 1, "max": 900, "step": 1, "default": 120},
            {"name": "SwipeDurationMs", "label": "滑动时长(ms)", "type": "number", "min": 120, "max": 1200, "step": 10, "default": 180},
            {"name": "Count", "label": "刷视频次数(0=无限)", "type": "number", "min": 0, "max": 100000, "step": 1, "default": 0},
        ],
        "min_max_pairs": [("MinIntervalSeconds", "MaxIntervalSeconds", "最短停留", "最长停留")],
    },
    "mirror": {
        "label": "手机投屏",
        "detail": "启动 scrcpy 投屏窗口，直接在电脑上查看和操作手机。",
        "type": "cmd",
        "path": TOOLS_ROOT / "launch-android-control.cmd",
        "options": [],
    },
}

PATTERN_TO_KEY = {
    "douyin-auto-swipe.ps1": "douyin",
    "xiaohongshu-auto-swipe.ps1": "xhs_video",
    "xiaohongshu-recommend-browse.ps1": "xhs_recommend",
    "kuaishou-auto-swipe.ps1": "kuaishou",
}


SEQUENCE_LOCK = threading.Lock()
SEQUENCE_STOP_EVENT = threading.Event()
SEQUENCE_THREAD: threading.Thread | None = None
SEQUENCE_STATE: dict = {
    "running": False,
    "message": "未启动",
    "steps": [],
    "step_stop_mode": "exit",
    "total_cycles": 1,
    "completed_cycles": 0,
    "current_cycle": 0,
    "current_step_index": -1,
    "current_step_label": "",
    "started_at": "",
    "updated_at": "",
    "last_error": "",
}


def now_text() -> str:
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


def sequence_tools() -> list[dict]:
    return [
        {"key": key, "label": value["label"]}
        for key, value in TOOLS.items()
        if value.get("type") == "powershell"
    ]


def sequence_snapshot() -> dict:
    with SEQUENCE_LOCK:
        return json.loads(json.dumps(SEQUENCE_STATE, ensure_ascii=False))


def update_sequence_state(**kwargs: object) -> None:
    with SEQUENCE_LOCK:
        SEQUENCE_STATE.update(kwargs)
        SEQUENCE_STATE["updated_at"] = now_text()


def json_response(handler: BaseHTTPRequestHandler, status: int, payload: dict) -> None:
    data = json.dumps(payload).encode("utf-8")
    handler.send_response(status)
    handler.send_header("Content-Type", "application/json; charset=utf-8")
    handler.send_header("Content-Length", str(len(data)))
    handler.end_headers()
    handler.wfile.write(data)


def text_response(handler: BaseHTTPRequestHandler, status: int, body: bytes, content_type: str) -> None:
    handler.send_response(status)
    handler.send_header("Content-Type", content_type)
    handler.send_header("Content-Length", str(len(body)))
    handler.end_headers()
    handler.wfile.write(body)


def run_powershell(command: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["powershell", "-NoProfile", "-Command", command],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )


def get_connected_devices() -> list[dict]:
    if not ADB.exists():
        return []

    result = subprocess.run(
        [str(ADB), "devices", "-l"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    devices: list[dict] = []
    for raw_line in result.stdout.splitlines()[1:]:
        line = raw_line.strip()
        if not line:
            continue
        parts = line.split()
        serial = parts[0]
        state = parts[1] if len(parts) > 1 else "unknown"
        model = ""
        for part in parts[2:]:
            if part.startswith("model:"):
                model = part.split(":", 1)[1]
                break
        devices.append({"serial": serial, "state": state, "model": model})
    return devices


def get_running_automations() -> list[dict]:
    command = r"""
$items = Get-CimInstance Win32_Process | Where-Object {
  $_.Name -eq 'powershell.exe' -and $_.CommandLine
} | Select-Object ProcessId, CommandLine
$items | ConvertTo-Json -Compress
"""
    result = run_powershell(command)
    if result.returncode != 0 or not result.stdout.strip():
        return []

    try:
        parsed = json.loads(result.stdout)
    except json.JSONDecodeError:
        return []

    if isinstance(parsed, dict):
        parsed = [parsed]

    running: list[dict] = []
    for item in parsed:
        command_line = item.get("CommandLine", "")
        matched_key = None
        for pattern, key in PATTERN_TO_KEY.items():
            if pattern in command_line:
                matched_key = key
                break
        if matched_key:
            running.append(
                {
                    "pid": item.get("ProcessId"),
                    "key": matched_key,
                    "label": TOOLS[matched_key]["label"],
                    "command": command_line,
                }
            )
    return running


def read_log_tail(log_path: Path, max_lines: int = 8) -> str:
    if not log_path.exists():
        return ""
    try:
        lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return ""
    tail = lines[-max_lines:]
    return "\n".join(tail).strip()


def build_script_args(tool: dict, raw_options: dict | None) -> tuple[list[str], str | None]:
    options = tool.get("options", [])
    raw_options = raw_options or {}
    if not isinstance(raw_options, dict):
        return [], "参数格式错误。"

    parsed_values: dict[str, int] = {}
    args: list[str] = []

    for option in options:
        name = option["name"]
        raw_value = raw_options.get(name, option.get("default"))
        if raw_value in (None, ""):
            raw_value = option.get("default")

        if option.get("type") == "number":
            try:
                value = int(str(raw_value).strip())
            except (TypeError, ValueError):
                return [], f"{option['label']} 需要数字。"

            min_value = option.get("min")
            max_value = option.get("max")
            if min_value is not None and value < min_value:
                return [], f"{option['label']} 不能小于 {min_value}。"
            if max_value is not None and value > max_value:
                return [], f"{option['label']} 不能大于 {max_value}。"
        else:
            return [], f"不支持的参数类型：{option.get('type')}"

        parsed_values[name] = value
        args.extend([f"-{name}", str(value)])

    for low_key, high_key, low_label, high_label in tool.get("min_max_pairs", []):
        if low_key in parsed_values and high_key in parsed_values:
            if parsed_values[low_key] > parsed_values[high_key]:
                return [], f"{low_label} 不能大于 {high_label}。"

    return args, None


def parse_sequence_steps(raw_steps: object) -> tuple[list[dict], str | None]:
    if not isinstance(raw_steps, list) or not raw_steps:
        return [], "轮播步骤不能为空。"

    steps: list[dict] = []
    for index, raw_step in enumerate(raw_steps, start=1):
        if not isinstance(raw_step, dict):
            return [], f"第 {index} 步格式错误。"

        tool_key = str(raw_step.get("tool", "")).strip()
        if tool_key not in TOOLS:
            return [], f"第 {index} 步工具无效。"

        tool = TOOLS[tool_key]
        if tool.get("type") != "powershell":
            return [], f"第 {index} 步不支持该工具。"

        try:
            minutes = int(str(raw_step.get("minutes", "")).strip())
        except (TypeError, ValueError):
            return [], f"第 {index} 步时长必须是数字。"

        if minutes < 1 or minutes > 1440:
            return [], f"第 {index} 步时长范围应为 1-1440 分钟。"

        raw_options = raw_step.get("options")
        _, option_error = build_script_args(tool, raw_options if isinstance(raw_options, dict) else {})
        if option_error:
            return [], f"第 {index} 步参数错误：{option_error}"

        steps.append(
            {
                "tool": tool_key,
                "label": tool["label"],
                "minutes": minutes,
                "options": raw_options if isinstance(raw_options, dict) else {},
            }
        )

    return steps, None


def start_tool(tool_key: str, raw_options: dict | None = None) -> tuple[bool, str]:
    tool = TOOLS.get(tool_key)
    if not tool:
        return False, "未识别的工具。"

    running = get_running_automations()
    if any(item.get("key") == tool_key for item in running):
        return False, f"{tool['label']} 已在运行，请先停止后再启动。"

    path = Path(tool["path"])
    if not path.exists():
        return False, f"找不到文件：{path}"

    script_args, option_error = build_script_args(tool, raw_options)
    if option_error:
        return False, option_error

    if tool["type"] == "powershell":
        LOG_ROOT.mkdir(parents=True, exist_ok=True)
        ts = datetime.now().strftime("%Y%m%d-%H%M%S")
        log_path = LOG_ROOT / f"{tool_key}-{ts}.log"

        with log_path.open("a", encoding="utf-8") as fp:
            process = subprocess.Popen(
                ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(path), *script_args],
                cwd=str(TOOLS_ROOT),
                stdout=fp,
                stderr=fp,
            )

        time.sleep(1.2)
        exit_code = process.poll()
        if exit_code is not None:
            tail = read_log_tail(log_path)
            if tail:
                return False, f"启动失败（退出码 {exit_code}）：\n{tail}"
            return False, f"启动失败（退出码 {exit_code}），请检查脚本或设备状态。"

        return True, f"已启动：{tool['label']}，进程 PID {process.pid}。"
    else:
        creationflags = 0
        if hasattr(subprocess, "CREATE_NEW_CONSOLE"):
            creationflags |= subprocess.CREATE_NEW_CONSOLE
        process = subprocess.Popen(
            [str(path)],
            cwd=str(TOOLS_ROOT),
            shell=True,
            creationflags=creationflags,
        )

    return True, f"已启动：{tool['label']}，进程 PID {process.pid}。"


def run_sequence_worker(steps: list[dict], cycles: int, step_stop_mode: str) -> None:
    global SEQUENCE_THREAD

    update_sequence_state(
        running=True,
        message="轮播任务已启动。",
        steps=steps,
        step_stop_mode=step_stop_mode,
        total_cycles=cycles,
        completed_cycles=0,
        current_cycle=0,
        current_step_index=-1,
        current_step_label="",
        started_at=now_text(),
        last_error="",
    )

    try:
        for cycle in range(1, cycles + 1):
            if SEQUENCE_STOP_EVENT.is_set():
                break

            update_sequence_state(current_cycle=cycle, message=f"开始第 {cycle} 轮。")

            for step_index, step in enumerate(steps):
                if SEQUENCE_STOP_EVENT.is_set():
                    break

                update_sequence_state(
                    current_step_index=step_index,
                    current_step_label=step["label"],
                    message=f"第 {cycle} 轮，第 {step_index + 1} 步：{step['label']}",
                )

                ok, start_message = start_tool(step["tool"], step.get("options", {}))
                update_sequence_state(message=start_message)
                if not ok:
                    update_sequence_state(last_error=start_message)
                    return

                wait_seconds = step["minutes"] * 60
                end_at = time.monotonic() + wait_seconds
                while time.monotonic() < end_at:
                    if SEQUENCE_STOP_EVENT.wait(timeout=1.0):
                        break

                stop_ok, stop_message = stop_automations(step_stop_mode)
                update_sequence_state(message=stop_message)
                if not stop_ok and not SEQUENCE_STOP_EVENT.is_set():
                    update_sequence_state(last_error=stop_message)
                    return

                if SEQUENCE_STOP_EVENT.is_set():
                    break

            update_sequence_state(completed_cycles=cycle)
            if SEQUENCE_STOP_EVENT.is_set():
                break

        if SEQUENCE_STOP_EVENT.is_set():
            update_sequence_state(message="轮播任务已手动停止。")
        elif sequence_snapshot().get("last_error"):
            pass
        else:
            update_sequence_state(message="轮播任务已完成。")
    finally:
        update_sequence_state(
            running=False,
            current_cycle=0,
            current_step_index=-1,
            current_step_label="",
        )
        SEQUENCE_STOP_EVENT.clear()
        with SEQUENCE_LOCK:
            SEQUENCE_THREAD = None


def start_sequence(raw_steps: object, cycles: object, step_stop_mode: str) -> tuple[bool, str]:
    global SEQUENCE_THREAD

    try:
        cycles_value = int(str(cycles).strip())
    except (TypeError, ValueError):
        return False, "循环次数必须是数字。"

    if cycles_value < 1 or cycles_value > 999:
        return False, "循环次数范围应为 1-999。"

    if step_stop_mode not in ("stay", "exit"):
        return False, "每步结束方式无效。"

    steps, step_error = parse_sequence_steps(raw_steps)
    if step_error:
        return False, step_error

    if sequence_snapshot().get("running"):
        return False, "轮播任务已在运行，请先停止。"

    SEQUENCE_STOP_EVENT.clear()
    worker = threading.Thread(
        target=run_sequence_worker,
        args=(steps, cycles_value, step_stop_mode),
        daemon=True,
        name="sequence-worker",
    )
    with SEQUENCE_LOCK:
        SEQUENCE_THREAD = worker
    worker.start()
    return True, f"轮播任务已启动，共 {cycles_value} 轮。"


def request_sequence_stop() -> bool:
    running = bool(sequence_snapshot().get("running"))
    if running:
        SEQUENCE_STOP_EVENT.set()
    return running


def stop_sequence(stop_mode: str = "exit") -> tuple[bool, str]:
    if stop_mode not in ("stay", "exit"):
        stop_mode = "exit"

    was_running = request_sequence_stop()
    ok, message = stop_automations(stop_mode)
    if was_running:
        return ok, f"已发送轮播停止请求。\n{message}"
    return ok, message


def send_home_to_connected_devices() -> tuple[bool, str]:
    devices = [item for item in get_connected_devices() if item.get("state") == "device"]
    if not devices:
        return False, "未检测到可用设备，无法执行退出 App。"

    failed: list[str] = []
    for device in devices:
        serial = device.get("serial", "")
        if not serial:
            continue
        result = subprocess.run(
            [str(ADB), "-s", serial, "shell", "input", "keyevent", "3"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            check=False,
        )
        if result.returncode != 0:
            failed.append(serial)

    if failed:
        return False, f"已停止脚本，但这些设备退出 App 失败：{', '.join(failed)}。"
    return True, "已停止脚本并退出 App（返回桌面）。"


def stop_automations(mode: str = "stay") -> tuple[bool, str]:
    if not STOP_SCRIPT.exists():
        return False, f"找不到停止脚本：{STOP_SCRIPT}"

    result = subprocess.run(
        ["powershell.exe", "-ExecutionPolicy", "Bypass", "-File", str(STOP_SCRIPT)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    output = (result.stdout or "").strip() or (result.stderr or "").strip() or "停止命令已执行。"

    if mode != "exit":
        return result.returncode == 0, output

    home_ok, home_message = send_home_to_connected_devices()
    stop_ok = result.returncode == 0
    if stop_ok and home_ok:
        return True, home_message

    combined = output
    if home_message:
        combined = f"{output}\n{home_message}" if output else home_message
    return False, combined


def build_status_payload() -> dict:
    devices = get_connected_devices()
    running = get_running_automations()
    sequence = sequence_snapshot()
    return {
        "devices": devices,
        "running": running,
        "tools": [
            {
                "key": key,
                "label": value["label"],
                "detail": value["detail"],
                "options": value.get("options", []),
            }
            for key, value in TOOLS.items()
        ],
        "sequence": sequence,
        "sequence_tools": sequence_tools(),
    }


class PhoneDashboardHandler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path == "/api/status":
            json_response(self, 200, build_status_payload())
            return

        if parsed.path == "/":
            return self._serve_file(WEB_ROOT / "index.html", "text/html; charset=utf-8")
        if parsed.path == "/app.js":
            return self._serve_file(WEB_ROOT / "app.js", "application/javascript; charset=utf-8")
        if parsed.path == "/styles.css":
            return self._serve_file(WEB_ROOT / "styles.css", "text/css; charset=utf-8")
        if parsed.path == "/favicon.ico":
            self.send_response(204)
            self.end_headers()
            return

        text_response(self, 404, b"Not found", "text/plain; charset=utf-8")

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length) if length else b"{}"
        try:
            payload = json.loads(raw.decode("utf-8"))
        except json.JSONDecodeError:
            payload = {}

        if parsed.path == "/api/start":
            tool_key = payload.get("tool", "")
            raw_options = payload.get("options") if isinstance(payload, dict) else None
            ok, message = start_tool(tool_key, raw_options)
            json_response(self, 200 if ok else 400, {"ok": ok, "message": message})
            return

        if parsed.path == "/api/stop":
            stop_mode = payload.get("mode", "stay") if isinstance(payload, dict) else "stay"
            if stop_mode not in ("stay", "exit"):
                stop_mode = "stay"
            request_sequence_stop()
            ok, message = stop_automations(stop_mode)
            json_response(self, 200 if ok else 500, {"ok": ok, "message": message})
            return

        if parsed.path == "/api/sequence/start":
            steps = payload.get("steps") if isinstance(payload, dict) else None
            cycles = payload.get("cycles", 1) if isinstance(payload, dict) else 1
            step_stop_mode = payload.get("step_stop_mode", "exit") if isinstance(payload, dict) else "exit"
            ok, message = start_sequence(steps, cycles, step_stop_mode)
            json_response(self, 200 if ok else 400, {"ok": ok, "message": message})
            return

        if parsed.path == "/api/sequence/stop":
            stop_mode = payload.get("mode", "exit") if isinstance(payload, dict) else "exit"
            ok, message = stop_sequence(stop_mode)
            json_response(self, 200 if ok else 500, {"ok": ok, "message": message})
            return

        text_response(self, 404, b"Not found", "text/plain; charset=utf-8")

    def log_message(self, format: str, *args: object) -> None:
        return

    def _serve_file(self, path: Path, content_type: str) -> None:
        if not path.exists():
            text_response(self, 404, b"Not found", "text/plain; charset=utf-8")
            return
        text_response(self, 200, path.read_bytes(), content_type)


def main() -> int:
    if not WEB_ROOT.exists():
        print(f"Web root not found: {WEB_ROOT}")
        return 1

    server = ThreadingHTTPServer((HOST, PORT), PhoneDashboardHandler)
    url = f"http://{HOST}:{PORT}"
    print(f"Phone dashboard running at {url}")

    if os.environ.get("PHONE_DASHBOARD_NO_BROWSER") != "1":
        webbrowser.open(url)

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
