#!/usr/bin/env python3
"""Benchmark foreground shell commands by their startup log marker."""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import selectors
import shlex
import signal
import statistics
import subprocess
import tempfile
import time
from collections.abc import Sequence
from contextlib import ExitStack
from dataclasses import asdict, dataclass
from pathlib import Path


@dataclass
class RunResult:
    startup_ms: float
    peak_main_rss_bytes: int
    settled_main_rss_bytes: int


def main_rss_bytes(pid: int) -> int:
    try:
        status = Path(f"/proc/{pid}/status").read_text()
    except OSError:
        return 0
    for line in status.splitlines():
        if line.startswith("VmRSS:"):
            return int(line.split()[1]) * 1024
    return 0


def stop_process(process: subprocess.Popen[bytes]) -> None:
    def group_exists() -> bool:
        try:
            os.killpg(process.pid, 0)
        except ProcessLookupError:
            return False
        return True

    def wait_for_group(timeout_s: float) -> bool:
        deadline = time.monotonic() + timeout_s
        while group_exists() and time.monotonic() < deadline:
            if process.poll() is None:
                try:
                    _ = process.wait(timeout=0.05)
                except subprocess.TimeoutExpired:
                    pass
            else:
                time.sleep(0.05)
        return not group_exists()

    try:
        os.killpg(process.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    if not wait_for_group(5):
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        _ = wait_for_group(5)
    if process.poll() is None:
        _ = process.wait(timeout=5)


def run_once(
    command: Sequence[str],
    cache_dir: Path,
    marker: str,
    timeout_s: float,
    settle_ms: int,
) -> RunResult:
    env = os.environ.copy()
    env["XDG_CACHE_HOME"] = str(cache_dir)
    started = time.perf_counter()
    process = subprocess.Popen(
        command,
        env=env,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        bufsize=0,
        start_new_session=True,
    )
    output_tail: list[str] = []
    ready_at: float | None = None
    peak_rss = 0
    settled_rss = 0
    marker_bytes = marker.encode()
    buffer = bytearray()
    try:
        stdout = process.stdout
        if stdout is None:
            raise RuntimeError("Failed to capture benchmark output")
        with selectors.DefaultSelector() as selector:
            _ = selector.register(stdout, selectors.EVENT_READ)
            while True:
                now = time.perf_counter()
                if ready_at is None and now - started > timeout_s:
                    raise RuntimeError("Timed out waiting for startup marker")
                if ready_at is not None:
                    if process.poll() is not None:
                        raise RuntimeError("Command exited before RSS settling completed")
                    if (now - ready_at) * 1000 >= settle_ms:
                        settled_rss = main_rss_bytes(process.pid)
                        if settled_rss <= 0:
                            raise RuntimeError("Failed to read settled main-process RSS")
                        break
                for _key, _ in selector.select(timeout=0.05):
                    chunk = os.read(stdout.fileno(), 65536)
                    if chunk == b"":
                        if process.poll() is not None:
                            raise RuntimeError(
                                f"Command exited with status {process.returncode} before settling"
                            )
                        continue
                    buffer.extend(chunk)
                    *lines, remainder = buffer.split(b"\n")
                    buffer = bytearray(remainder)
                    for raw_line in lines:
                        line = raw_line.decode(errors="replace").rstrip()
                        output_tail.append(line)
                        output_tail = output_tail[-30:]
                        if marker_bytes in raw_line and ready_at is None:
                            ready_at = time.perf_counter()
                peak_rss = max(peak_rss, main_rss_bytes(process.pid))
        if ready_at is None:
            raise RuntimeError("Startup marker was not observed")
        return RunResult(
            startup_ms=(ready_at - started) * 1000,
            peak_main_rss_bytes=peak_rss,
            settled_main_rss_bytes=settled_rss,
        )
    except Exception as error:
        tail = "\n".join(output_tail)
        raise RuntimeError(f"{error}\nRecent output:\n{tail}") from error
    finally:
        stop_process(process)


def percentile95(values: Sequence[float]) -> float:
    ordered = sorted(values)
    return ordered[max(0, math.ceil(len(ordered) * 0.95) - 1)]


def summarize(results: Sequence[RunResult]) -> dict[str, float | int]:
    startups = [result.startup_ms for result in results]
    peaks = [result.peak_main_rss_bytes for result in results]
    settled = [result.settled_main_rss_bytes for result in results]
    return {
        "runs": len(results),
        "startup_median_ms": statistics.median(startups),
        "startup_p95_ms": percentile95(startups),
        "startup_min_ms": min(startups),
        "startup_max_ms": max(startups),
        "peak_main_rss_median_bytes": int(statistics.median(peaks)),
        "settled_main_rss_median_bytes": int(statistics.median(settled)),
    }


def parse_variant(value: str) -> tuple[str, list[str]]:
    name, separator, raw_command = value.partition("=")
    command = shlex.split(raw_command)
    if not separator or not name or not command:
        raise argparse.ArgumentTypeError("variants must use NAME=COMMAND")
    if re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", name) is None:
        raise argparse.ArgumentTypeError(
            "variant names must start with an alphanumeric character and contain "
            + "only alphanumerics, dots, underscores, and hyphens"
        )
    return name, command


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__,
        epilog=(
            'Example: benchmark_startup.py --runs 20 --mode warm '
            + '--variant dynamic="quickshell -n -p /path/to/shell.qml"'
        ),
    )
    _ = parser.add_argument("--variant", action="append", required=True, type=parse_variant)
    _ = parser.add_argument("--runs", type=int, default=20, help="runs per variant")
    _ = parser.add_argument("--mode", choices=("cold", "warm"), default="warm")
    _ = parser.add_argument("--marker", default="Configuration Loaded")
    _ = parser.add_argument("--timeout", type=float, default=30.0)
    _ = parser.add_argument("--settle-ms", type=int, default=1000)
    _ = parser.add_argument("--work-dir", type=Path, required=True)
    _ = parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.runs < 1 or args.timeout <= 0 or args.settle_ms < 0:
        parser.error("runs and timeout must be positive; settle-ms cannot be negative")
    variant_input: list[tuple[str, list[str]]] = args.variant
    names = [name for name, _ in variant_input]
    if len(names) != len(set(names)):
        parser.error("variant names must be unique")
    args.work_dir.mkdir(parents=True, exist_ok=True)

    results_by_name: dict[str, list[RunResult]] = {name: [] for name in names}
    with ExitStack() as stack:
        warm_caches = {
            name: Path(
                stack.enter_context(
                    tempfile.TemporaryDirectory(prefix=f"{name}-warm-", dir=args.work_dir)
                )
            )
            for name in names
        }
        for round_index in range(args.runs):
            ordered = variant_input if round_index % 2 == 0 else list(reversed(variant_input))
            for name, command in ordered:
                if args.mode == "cold":
                    with tempfile.TemporaryDirectory(
                        prefix=f"{name}-cold-", dir=args.work_dir
                    ) as cold_cache:
                        result = run_once(
                            command, Path(cold_cache), args.marker, args.timeout, args.settle_ms
                        )
                else:
                    result = run_once(
                        command, warm_caches[name], args.marker, args.timeout, args.settle_ms
                    )
                _ = results_by_name[name].append(result)
                print(
                    f"{name} round {round_index + 1}: "
                    f"{result.startup_ms:.1f} ms, "
                    f"settled main RSS {result.settled_main_rss_bytes / 1048576:.1f} MiB",
                    flush=True,
                )
    variants: list[dict[str, object]] = []
    for name, command in variant_input:
        results = results_by_name[name]
        _ = variants.append({
            "name": name,
            "command": command,
            "results": [asdict(result) for result in results],
            "summary": summarize(results),
        })
    report: dict[str, object] = {"mode": args.mode, "variants": variants}
    rendered = json.dumps(report, indent=2) + "\n"
    args.output.write_text(rendered)
    print(f"Wrote {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
