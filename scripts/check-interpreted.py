"""Runs every example of Mirco twice, interpreted and built, and compares
what both leave: the standard output, the exit status and, for a cell of
the notebook, every file it wrote.

    HILDE=/path/to/hilde python3 scripts/check-interpreted.py [name...]

A cell that runs on several ranks starts programmes of its own and is left
out, as is an example the compiler must refuse.  An example whose name is
in needs_duckdb is left out where --no-duckdb is given.  Exit 0 when every
example is the same both ways, 1 when one is not, 9 when nothing ran.
"""
import filecmp
import os
import re
import subprocess
import sys
import tempfile

needs_duckdb = ("StoreDuckDb",)


def examples(root, work):
    found = []
    for folder in ("examples/scripts", "examples/units"):
        for name in sorted(os.listdir(os.path.join(root, folder))):
            if name.endswith(".hiq") and not name.startswith("Wrong"):
                found.append((name[:-4], os.path.join(root, folder, name), False))
    notebook = os.path.join(root, "examples/notebook/Verkauf.hnb")
    if not os.path.isfile(notebook):
        print("examples/notebook: left out, not in this tree")
        return found
    with open(notebook, encoding="utf-8") as f:
        parts = re.split(r"^--- cell (.*)$", f.read(), flags=re.M)
    for head, source in zip(parts[1::2], parts[2::2]):
        if "sperli" in head:
            continue
        name = head.split()[0]
        path = os.path.join(work, name + ".hiq")
        with open(path, "w", encoding="utf-8") as f:
            f.write(source)
        found.append((name, path, True))
    return found


def run(hilde, modules, root, work, way, name, source, cell):
    """The exit status and the output of one example, run one way."""
    home = os.path.join(work, way)
    state = os.path.join(home, "state")
    os.makedirs(state, exist_ok=True)
    env = dict(os.environ, HILDE_TREE=os.path.dirname(hilde))
    if cell:
        for data in ("verkauf.csv", "hosts.txt"):
            with open(os.path.join(root, "examples/notebook", data), "rb") as f:
                content = f.read()
            with open(os.path.join(home, data), "wb") as f:
                f.write(content)
        env.update(MIRCO_NOTEBOOK_STATE=state, MIRCO_NOTEBOOK_WRITTEN=os.path.join(home, "written"))
    if way == "interpreted":
        command = [hilde, "run", "--interpret", modules, source]
    else:
        with open(source, encoding="utf-8") as f:
            module = re.search(r"^module body ([\w.]+) is", f.read(), re.M).group(1)
        programme = os.path.join(work, name + ".programme")
        built = subprocess.run([hilde, "compile", modules, source, f"--entrypoint={module}:main", "--output=" + programme],
                               cwd=home, stdin=subprocess.DEVNULL, capture_output=True, check=False)
        if built.returncode != 0:
            return "not built", built.stderr[-2000:]
        command = [programme]
    done = subprocess.run(command, cwd=home, env=env, stdin=subprocess.DEVNULL, capture_output=True, check=False)
    if done.stderr:
        print(f"{name} {way}: " + done.stderr.decode("utf-8", "replace")[:600])
    return done.returncode, done.stdout


def main():
    hilde_tree = os.environ.get("HILDE", "")
    hilde = os.path.join(os.path.abspath(hilde_tree), "hilde")
    root = os.getcwd()
    if not hilde_tree or not os.access(hilde, os.X_OK) or not os.path.isfile(os.path.join(root, "hilde.toml")):
        print("check-interpreted: NOT RUN -- HILDE=<built Hilde tree>, from the root of the package")
        return 9
    names = [a for a in sys.argv[1:] if a != "--no-duckdb"]
    tree = os.path.dirname(hilde)
    modules = f"--modules={root}/src:{tree}/standard/src:{tree}/bindings/generated"
    same = 0
    total = 0
    with tempfile.TemporaryDirectory(prefix="mirco-interpreted.") as work:
        for name, source, cell in examples(root, work):
            if names and name not in names:
                continue
            if "--no-duckdb" in sys.argv and name in needs_duckdb:
                print(f"{name}: left out, no DuckDB here")
                continue
            total += 1
            interpreted = run(hilde, modules, root, work, "interpreted", name, source, cell)
            built = run(hilde, modules, root, work, "built", name, source, cell)
            alike = interpreted == built and built[0] == 0
            files = 0
            if cell:
                left = [sorted(os.listdir(os.path.join(work, way, "state"))) for way in ("interpreted", "built")]
                files = len(left[1])
                _, differ, missing = filecmp.cmpfiles(os.path.join(work, "interpreted/state"), os.path.join(work, "built/state"),
                                                      left[1], shallow=False)
                alike = alike and left[0] == left[1] and not differ and not missing
            same += alike
            print(f"{name}: " + (f"same, output {len(built[1])} bytes, files {files}" if alike else f"DIFFERENT {interpreted} {built}"),
                  flush=True)
    print(f"check-interpreted: examples={total} same={same} differ={total - same}")
    if total == 0:
        return 9
    return 0 if same == total else 1


if __name__ == "__main__":
    sys.exit(main())
