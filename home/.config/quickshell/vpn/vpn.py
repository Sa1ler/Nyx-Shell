#!/usr/bin/env python3
"""Бэкенд VPN: подписка -> конфиги Xray и sing-box -> служба nyx-vpn."""
import base64, json, os, socket, subprocess, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlsplit, parse_qs, unquote

DIR = Path(__file__).resolve().parent
DATA, RUN = DIR / "data.json", DIR / "run"
PORT = 20808

def b64(s):
    s = s.strip().replace("-", "+").replace("_", "/")
    return base64.b64decode(s + "=" * (-len(s) % 4)).decode()

def load():
    try: return json.loads(DATA.read_text())
    except (OSError, ValueError): return {"url": "", "servers": [], "active": 0}

def save(path, obj):
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f: json.dump(obj, f, ensure_ascii=False, indent=1)

def parse(link):
    """Ссылка сервера -> (имя, подпись, хост, outbound для Xray)."""
    scheme = link.split("://")[0]
    if scheme == "vmess":
        v = json.loads(b64(link[8:]))
        q = {"type": v.get("net", "tcp"), "security": v.get("tls") or "none", "sni": v.get("sni"),
             "host": v.get("host"), "path": v.get("path"), "serviceName": v.get("path")}
        name, host, port = v.get("ps"), v["add"], int(v["port"])
        settings = {"id": v["id"], "security": v.get("scy") or "auto"}
    else:
        if scheme == "ss" and "@" not in link:
            body, _, tag = link[5:].partition("#")
            link = "ss://" + b64(body) + "#" + tag
        u = urlsplit(link)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        name, host, port, user = unquote(u.fragment), u.hostname, u.port, unquote(u.username or "")
        if scheme == "vless":
            settings = {"id": user, "encryption": q.get("encryption", "none"), "flow": q.get("flow", "")}
        elif scheme == "trojan":
            q.setdefault("security", "tls")
            settings = {"password": user}
        elif scheme == "ss":
            method, pw = (user, unquote(u.password)) if u.password else b64(user).split(":", 1)
            settings = {"method": method, "password": pw}
        else:
            raise ValueError("протокол не поддерживается: " + scheme)

    net, sec = q.get("type") or "tcp", q.get("security") or "none"
    stream = {"network": net, "security": sec}
    sni = q.get("sni") or q.get("host") or host
    if sec == "tls":
        stream["tlsSettings"] = {"serverName": sni, "fingerprint": q.get("fp") or "chrome"}
        if q.get("alpn"): stream["tlsSettings"]["alpn"] = q["alpn"].split(",")
    elif sec == "reality":
        stream["realitySettings"] = {"serverName": sni, "fingerprint": q.get("fp") or "chrome",
            "publicKey": q.get("pbk", ""), "shortId": q.get("sid", ""), "spiderX": q.get("spx", "")}
    path, hdr = q.get("path") or "/", q.get("host") or sni
    if net == "ws": stream["wsSettings"] = {"path": path, "host": hdr}
    elif net == "grpc": stream["grpcSettings"] = {"serviceName": q.get("serviceName") or ""}
    elif net == "httpupgrade": stream["httpupgradeSettings"] = {"path": path, "host": hdr}
    elif net == "xhttp":
        stream["xhttpSettings"] = {"path": path, "host": hdr, "mode": q.get("mode") or "auto"}
        if q.get("extra"): stream["xhttpSettings"]["extra"] = json.loads(q["extra"])
    out = {"protocol": "shadowsocks" if scheme == "ss" else scheme, "settings": {"address": host, "port": port, **settings}, "streamSettings": stream}
    label = " / ".join(x.upper() for x in (scheme, net, sec) if x != "none")
    return name or host, label, host, out

def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "v2rayN/7.0"})
    text = urllib.request.urlopen(req, timeout=20).read().decode().strip()
    if "://" not in text:
        try: text = b64(text)
        except ValueError: pass
    good = []
    for line in text.split():
        try: parse(line); good.append(line)
        except Exception: pass
    if not good: raise ValueError("в ответе нет поддерживаемых серверов")
    return good

def write_configs(link):
    _, _, host, out = parse(link)
    ip = socket.getaddrinfo(host, None, type=socket.SOCK_STREAM)[0][4][0]
    out["settings"]["address"] = ip  # IP заранее, чтобы DNS не зациклился через туннель
    RUN.mkdir(mode=0o700, exist_ok=True)
    save(RUN / "xray.json", {"log": {"loglevel": "warning"},
        "inbounds": [{"listen": "127.0.0.1", "port": PORT, "protocol": "socks", "settings": {"udp": True}}],
        "outbounds": [out]})
    save(RUN / "sing-box.json", {
        "log": {"level": "warn"},
        "dns": {"servers": [{"type": "https", "tag": "remote", "server": "1.1.1.1", "detour": "proxy"}]},
        "inbounds": [{"type": "tun", "address": ["172.19.0.1/30", "fdfe:dcba:9876::1/126"],
                      "auto_route": True, "strict_route": True}],
        "outbounds": [{"type": "socks", "tag": "proxy", "server": "127.0.0.1", "server_port": PORT},
                      {"type": "direct", "tag": "direct"}],
        "route": {"auto_detect_interface": True, "final": "proxy", "rules": [
            {"action": "sniff"},
            {"protocol": "dns", "action": "hijack-dns"},
            {"ip_cidr": [ip + ("/128" if ":" in ip else "/32")], "outbound": "direct"},
            {"ip_is_private": True, "outbound": "direct"}]}})

def systemctl(*a):
    return subprocess.run(["systemctl", *a, "nyx-vpn.service"], capture_output=True, text=True)

def status():
    d = load()
    servers = []
    for link in d["servers"]:
        name, label, _, _ = parse(link)
        servers.append({"name": name, "label": label})
    return {"servers": servers, "active": d["active"], "hasUrl": bool(d["url"]),
            "state": systemctl("is-active").stdout.strip()}

def ping(link):
    """Время TCP-соединения с сервером, мс; -1, если не отвечает."""
    try:
        _, _, host, out = parse(link)
        start = time.monotonic()
        socket.create_connection((host, out["settings"]["port"]), timeout=2).close()
        return round((time.monotonic() - start) * 1000)
    except Exception:
        return -1

def main():
    cmd, arg = (sys.argv[1:] + ["", ""])[:2]
    d = load()
    if cmd == "ping":
        with ThreadPoolExecutor(16) as pool:
            print(json.dumps({"pings": list(pool.map(ping, d["servers"]))}))
        return
    if cmd == "ip":
        with urllib.request.urlopen("https://api.ipify.org", timeout=8) as r:
            print(json.dumps({"ip": r.read().decode().strip()}))
        return
    if cmd in ("add", "update"):
        url = (os.environ.get("NYX_SUB") or arg or input("ссылка: ")).strip() if cmd == "add" else d["url"]
        if not url.startswith(("https://", "http://")): raise ValueError("нужна ссылка https://")
        save(DATA, {"url": url, "servers": fetch(url), "active": 0})
    elif cmd == "up":
        i = int(arg) if arg else d["active"]
        if not d["servers"]: raise ValueError("сначала добавьте подписку")
        write_configs(d["servers"][i])
        d["active"] = i
        save(DATA, d)
        r = systemctl("restart")
        if r.returncode: raise ValueError(r.stderr.strip())
    elif cmd == "down":
        systemctl("stop")
    print(json.dumps(status(), ensure_ascii=False))

try: main()
except Exception as e:
    print(json.dumps({"error": str(e)}, ensure_ascii=False)); sys.exit(1)
