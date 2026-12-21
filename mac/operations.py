"""Prepare a user job and route files offline. No launchctl or tunnel operations."""

import argparse
import fcntl
import hashlib
import http.client
import json
import os
from pathlib import Path
import plistlib
import re
import signal
import socket
import stat
import subprocess
import sys
import tempfile
import time

JOB = "local.bonsai.origin"
PLIST = JOB + ".plist"
ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = re.compile(rb'(?m)^([ \t]*(?:- +)?service: +http://127\.0\.0\.1:)([0-9]+)([ \t]*\r?)$')


def require(value):
    if not value:
        raise ValueError()


def private(path, directory=False):
    info = path.lstat()
    require(info.st_uid == os.getuid() and not info.st_mode & 0o077)
    if directory:
        require(stat.S_ISDIR(info.st_mode))
    else:
        require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1)
    return info


def absolute(value):
    path = Path(value)
    require(path.is_absolute() and not path.is_symlink())
    return path.resolve(strict=True)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def run(*args):
    return subprocess.run(args, capture_output=True, timeout=10, check=True).stdout


def route_pair(original, node_port, swift_port):
    # Accept one literal local upstream only. Preserve every other byte.
    matches = list(UPSTREAM.finditer(original))
    require(len(matches) == 1 and 1 <= node_port <= 65535 and node_port != swift_port)
    match = matches[0]
    require(match[2] == str(node_port).encode())
    return original[:match.start(2)] + str(swift_port).encode() + original[match.end(2):]


def package_hashes(package):
    paths = ["start", "Shadow", "dist/index.html", "dist/styles.css", "dist/app.js"]
    for name in paths:
        path = package / name
        require(path.is_file() and not path.is_symlink())
        if name in ("start", "Shadow"):
            require(os.access(path, os.X_OK))
    return {name: digest((package / name).read_bytes()) for name in paths}


def job(directory, package):
    launcher = package / "start"
    require(launcher.is_file() and not launcher.is_symlink() and os.access(launcher, os.X_OK))
    require(launcher.read_bytes() == Path(__file__).with_name("run-origin.sh").read_bytes())
    require(not (package / "Shadow").is_symlink())
    run("/usr/bin/codesign", "--verify", "--strict", package / "Shadow")
    home = absolute(os.environ["CODEX_HOME"])
    labels = absolute(os.environ["BONSAI_LABELS"])
    policy = absolute(os.environ["BONSAI_ACCESS"])
    private(policy)
    settings = json.loads(policy.read_bytes())
    host = settings["host"]
    require(isinstance(host, str) and re.fullmatch("[a-zA-Z0-9.-]+", host))
    if not host.endswith(".invalid"):
        require(settings.get("keySource") == "cloudflare" and "publicKeys" not in settings)
    zone = os.environ["BONSAI_ZONE"]
    port = int(os.environ["BONSAI_PORT"])
    require(home.is_dir() and labels.is_file() and zone and 49152 <= port <= 65535)
    channel = directory / "read.sock"
    require(len(os.fsencode(channel)) < 104)
    return {
        "Label": JOB, "ProgramArguments": [str(launcher)], "WorkingDirectory": str(package),
        "RunAtLoad": True, "KeepAlive": True, "ThrottleInterval": 30, "Umask": 0o077,
        "EnvironmentVariables": {
            "CODEX_HOME": str(home), "BONSAI_LABELS": str(labels), "BONSAI_ZONE": zone,
            "BONSAI_PORT": str(port), "BONSAI_ACCESS": str(policy),
            "BONSAI_HEALTH_SOCKET": str(channel),
        },
    }


def prepare(directory, package, config, node_port):
    private(config)
    original = config.read_bytes()
    spec = job(directory, package)
    port = int(spec["EnvironmentVariables"]["BONSAI_PORT"])
    candidate = route_pair(original, node_port, port)
    require(directory.is_absolute() and ROOT not in directory.parents and ROOT not in config.parents)
    hashes = package_hashes(package)
    subprocess.run([package / "Shadow", "check-origin"], cwd=package, capture_output=True,
                   env=spec["EnvironmentVariables"], timeout=10, check=True)
    directory.mkdir(mode=0o700)
    files = {PLIST: plistlib.dumps(spec), "node.yml": original, "swift.yml": candidate}
    for name, content in files.items():
        with (directory / name).open("xb") as output:
            output.write(content)
    run("/usr/bin/plutil", "-lint", directory / PLIST)
    record = {
        "source": str(config), "files": {name: digest(data) for name, data in files.items()},
        "package": hashes,
        "nodePort": node_port, "swiftPort": port,
    }
    with (directory / "plan").open("x") as output:
        json.dump(record, output)
    print("Prepared offline. Validate ingress separately.")


def read_plan(directory):
    private(directory, directory=True)
    record = directory / "plan"
    private(record)
    plan = json.loads(record.read_bytes())
    files = {}
    for name in [PLIST, "node.yml", "swift.yml"]:
        path = directory / name
        private(path)
        files[name] = path.read_bytes()
        require(plan["files"][name] == digest(files[name]))
    expected = route_pair(files["node.yml"], plan["nodePort"], plan["swiftPort"])
    require(expected == files["swift.yml"])
    return plan, files


def restore(directory, config):
    plan, files = read_plan(directory)
    require(str(config) == plan["source"])
    private(config)
    with config.open("rb") as current:
        fcntl.flock(current, fcntl.LOCK_EX | fcntl.LOCK_NB)
        original = os.fstat(current.fileno())
        require(os.path.samestat(original, private(config)))
        contents = current.read()
        if contents == files["node.yml"]:
            print("Node file already present. Verify the running connector separately.")
            return
        require(contents == files["swift.yml"])
        output = tempfile.NamedTemporaryFile(dir=config.parent, delete=False)
        pending = Path(output.name)
        try:
            with output:
                output.write(files["node.yml"])
                output.flush()
                os.fsync(output.fileno())
            require(os.path.samestat(original, private(config)))
            require(config.read_bytes() == contents)
            require(pending.read_bytes() == files["node.yml"])
            os.replace(pending, config)
            require(config.read_bytes() == files["node.yml"])
        finally:
            pending.unlink(missing_ok=True)
    print("Restored Node file. Connector reload and live verification still required.")


def listener(port, binary):
    lines = run("/usr/sbin/lsof", "-nP", "-iTCP:" + str(port), "-sTCP:LISTEN", "-Fpn")
    fields = [line for line in lines.decode().splitlines() if line.startswith(("p", "n"))]
    require(len(fields) == 2 and fields[0].startswith("p") and fields[1] == f"n127.0.0.1:{port}")
    pid = str(int(fields[0][1:]))
    images = run("/usr/sbin/lsof", "-nP", "-a", "-p", pid, "-d", "txt", "-Fn")
    require(b"n" + os.fsencode(binary) in images.splitlines())
    return pid


def denials(port, host):
    for route in ["/", "/data", "/app.js", "/styles.css"]:
        request = http.client.HTTPConnection("127.0.0.1", port, timeout=3)
        try:
            request.request("GET", route, headers={"Host": host})
            response = request.getresponse()
            require(response.status == 403 and response.read(10) == b"Forbidden")
        finally:
            request.close()


def observe(receiver, pid, wait, watch):
    deadline = time.monotonic() + wait
    observed = False
    while time.monotonic() < deadline:
        receiver.settimeout(max(0.001, deadline - time.monotonic()))
        try:
            event = receiver.recv(64)
        except socket.timeout:
            break
        if event == f"{pid} 0".encode():
            sys.exit("Authenticated inventory read failed.")
        require(event == f"{pid} 1".encode())
        observed = True
        if not watch:
            break
    if not observed and not watch:
        sys.exit("No authenticated inventory read observed before timeout.")
    return observed


def health(directory, wait, watch):
    plan, files = read_plan(directory)
    spec = plistlib.loads(files[PLIST])
    env = spec["EnvironmentVariables"]
    port = int(env["BONSAI_PORT"])
    require(port == plan["swiftPort"] and 1 <= wait <= 300)
    binary = Path(spec["WorkingDirectory"]) / "Shadow"
    require(package_hashes(binary.parent) == plan["package"])
    policy = Path(env["BONSAI_ACCESS"])
    private(policy)
    host = json.loads(policy.read_bytes())["host"]
    pid = listener(port, binary)
    denials(port, host)
    channel = directory / "read.sock"
    require(str(channel) == env["BONSAI_HEALTH_SOCKET"])
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as receiver:
        # Never unlink another probe's socket. Only clean up the one we bound.
        receiver.bind(str(channel))
        bound = channel.lstat()
        try:
            print("Waiting for an authenticated inventory read.", flush=True)
            while True:
                observed = observe(receiver, pid, wait, watch)
                require(listener(port, binary) == pid)
                require(package_hashes(binary.parent) == plan["package"])
                if not watch:
                    break
                denials(port, host)
                outcome = "Read observed." if observed else "Idle. No read observed."
                print("Listener and denials passed.", outcome, flush=True)
        finally:
            if os.path.samestat(bound, channel.lstat()):
                channel.unlink()
    print("Local listener, denials and authenticated read passed.")


def main():
    if sys.version_info < (3, 9):
        sys.exit("Python 3.9 or later required.")
    os.umask(0o077)
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="action", required=True)
    for name in ["prepare", "restore", "health"]:
        command = commands.add_parser(name)
        command.add_argument("directory", type=Path)
        if name == "prepare":
            command.add_argument("package")
            command.add_argument("node_port", type=int)
        if name == "health":
            command.add_argument("--wait", type=int, default=60)
            command.add_argument("--watch", action="store_true")
        else:
            command.add_argument("config")
    args = parser.parse_args()
    require(args.directory.is_absolute() and not args.directory.is_symlink())
    directory = args.directory.resolve()
    if args.action == "prepare":
        prepare(directory, absolute(args.package), absolute(args.config), args.node_port)
    elif args.action == "health":
        health(directory, args.wait, args.watch)
    else:
        restore(directory, absolute(args.config))


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(130)
    except Exception:
        sys.exit("Operation failed. Check the private plan, listener, read outcome and file state.")
