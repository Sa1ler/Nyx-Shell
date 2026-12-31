#!/usr/bin/env python3
"""cava, который слышит только выбранный плеер.

Создаётся невидимый приёмник, в него дополнительными связями PipeWire копируется
звук плеера (в колонки он идёт как раньше), а cava слушает только этот приёмник.
В stdin приходят строки "dbusName<TAB>identity<TAB>desktopEntry".
"""
import json
import os
import re
import select
import signal
import subprocess
import sys

SINK = "qs_widgets_viz"
CONFIG = f"""[general]
bars=96
framerate=60
[input]
method=pulse
source={SINK}.monitor
[output]
method=raw
raw_target=/dev/stdout
data_format=ascii
ascii_max_range=1000
channels=mono
"""


def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=5).stdout


def remove_sinks():
    for line in run("pactl", "list", "short", "modules").splitlines():
        if f"sink_name={SINK} " in line + " ":
            run("pactl", "unload-module", line.split()[0])


def create_sink():
    remove_sinks()  # мог остаться после аварийного завершения
    props = ("device.description=Widgets-Visualizer priority.session=0 priority.driver=0 "
             "node.always-process=true session.suspend-timeout-seconds=0")
    run("pactl", "load-module", "module-null-sink", f"sink_name={SINK}",
        f'sink_properties="{props}"')


def simple(name):
    """'Mozilla Firefox' -> 'mozillafirefox'"""
    return re.sub(r"[^a-z0-9]", "", str(name or "").lower())


def owner_pid(dbus_name):
    out = run("busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
              "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", dbus_name).split()
    return int(out[1]) if len(out) == 2 else 0


def ancestors(pid):
    """Сам процесс и все его родители (у браузеров звук играет дочерний процесс)."""
    while pid > 1:
        yield pid
        try:
            with open(f"/proc/{pid}/stat") as f:
                pid = int(f.read().rsplit(")", 1)[1].split()[1])
        except (OSError, ValueError, IndexError):
            return


def parse_target(line):
    dbus, identity, desktop = (line.split("\t") + ["", "", ""])[:3]
    if not dbus:
        return None
    suffix = dbus.removeprefix("org.mpris.MediaPlayer2.").split(".")[0]
    names = {simple(identity), simple(desktop.split(".")[-1]), simple(suffix)} - {""}
    return {"pid": owner_pid(dbus), "names": names}


def matching_streams(target, nodes, clients):
    """id потоков воспроизведения, принадлежащих плееру."""
    by_pid, by_name = [], []
    for node_id, props in nodes.items():
        if props.get("media.class") != "Stream/Output/Audio":
            continue
        client = clients.get(props.get("client.id"), {})
        pid = props.get("application.process.id") or client.get("application.process.id")
        if target["pid"] and pid and target["pid"] in ancestors(int(pid)):
            by_pid.append(node_id)
        keys = ("application.name", "application.process.binary", "node.name")
        if target["names"] & {simple(props.get(k)) for k in keys}:
            by_name.append(node_id)
    # по процессу точнее; по имени нужно для flatpak и подобных
    return set(by_pid or by_name)


def sync(target):
    """Приводит связи "плеер -> приёмник" к нужному состоянию."""
    nodes, clients, ports, links = {}, {}, [], set()
    for obj in json.loads(run("pw-dump") or "[]"):
        kind = obj.get("type", "").rsplit(":", 1)[-1]
        info = obj.get("info") or {}
        props = info.get("props") or {}
        if kind == "Node":
            nodes[obj["id"]] = props
        elif kind == "Client":
            clients[obj["id"]] = props
        elif kind == "Port":
            ports.append((obj["id"], info.get("direction"), props))
        elif kind == "Link":
            links.add((info.get("output-port-id"), info.get("input-port-id")))

    sink = next((i for i, p in nodes.items() if p.get("node.name") == SINK), None)
    if sink is None:
        return
    inputs = {p.get("audio.channel"): i for i, d, p in ports
              if d == "input" and p.get("node.id") == sink}
    streams = matching_streams(target, nodes, clients) if target else set()

    wanted = set()
    for port, direction, props in ports:
        if direction != "output" or props.get("node.id") not in streams or props.get("port.monitor"):
            continue
        channel = props.get("audio.channel")
        for name, inp in inputs.items():
            # моно и многоканальные потоки идут в оба канала
            if channel == name or channel not in inputs:
                wanted.add((port, inp))

    current = {link for link in links if link[1] in inputs.values()}
    for out, inp in wanted - current:
        run("pw-link", str(out), str(inp))
    for out, inp in current - wanted:
        run("pw-link", "-d", str(out), str(inp))


def main():
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    signal.signal(signal.SIGINT, lambda *_: sys.exit(0))
    cava = None
    try:
        create_sink()
        config = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "qs-widgets-cava")
        with open(config, "w") as f:
            f.write(CONFIG)
        cava = subprocess.Popen(["cava", "-p", config], stdin=subprocess.DEVNULL)
        target, buffer = None, b""
        while cava.poll() is None:
            if select.select([0], [], [], 1.0)[0]:
                chunk = os.read(0, 4096)
                if not chunk:           # Quickshell закрылся
                    break
                *lines, buffer = (buffer + chunk).split(b"\n")
                if lines:
                    target = parse_target(lines[-1].decode(errors="replace"))
            try:
                sync(target)
            except (subprocess.TimeoutExpired, json.JSONDecodeError) as error:
                print(error, file=sys.stderr, flush=True)
        return cava.poll() or 0
    finally:
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        if cava and cava.poll() is None:
            cava.terminate()
        remove_sinks()


if __name__ == "__main__":
    sys.exit(main())
