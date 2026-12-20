"""Parse hook and helper scripts without executing them or writing bytecode."""

import subprocess
import sys
from pathlib import Path


def check(staged):
    files = (["diff", "--cached", "--name-only", "--diff-filter=ACMRT"] if staged
             else ["ls-files", "--cached", "--others", "--exclude-standard"])
    names = subprocess.check_output(["git", *files, "-z"]).decode().split("\0")
    for name in filter(None, names):
        path = Path(name)
        shell = path.suffix == ".sh" or path.parent == Path(".githooks")
        if not shell and path.suffix != ".py":
            continue
        if staged:
            source = subprocess.check_output(["git", "show", ":" + name])
        elif path.is_file():
            source = path.read_bytes()
        else:
            continue
        if shell:
            result = subprocess.run(["sh", "-n"], input=source)
            if result.returncode:
                sys.exit(f"Invalid shell syntax in {name}")
        else:
            compile(source, name, "exec")


if __name__ == "__main__":
    check("--staged" in sys.argv)
