"""Check Git snapshots and prepare only the inputs used by Vesper."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys


# Match values, not references to OAuth fields. Never print the matching bytes.
SENSITIVE_VALUE = re.compile(
    rb"-----begin (?:[a-z0-9 ]+ )?private key-----"
    rb"|sk-[a-z0-9_-]{20,}|gh[pousr]_[a-z0-9]{25,}|github_pat_[a-z0-9_]{30,}"
    rb"|(?:akia|asia)[a-z0-9]{16}|eyj[\w-]{10,}\.eyj[\w-]{10,}\.[\w-]+"
    rb"|(?:api[_-]?key|secret|token|password)\s*=\s*[a-z0-9._~+/-]{8,}"
    rb"|bearer\s+[a-z0-9._~+/-]{8,}|https?://[^\s/:]+:[^\s/@]+@"
    rb"""|(?:api[_-]?key|client[_-]?secret|password|(?:access|refresh|id)[_-]?token|secret|token)"""
    rb"""(?:["']?\s*[:=]\s*["']|</key>\s*<string>)[^\s"'<>]{6,}"""
    rb'|"(?:access|refresh)"\s*:\s*"[^"]{8,}"'
)


def check(name, data):
    if SENSITIVE_VALUE.search(data.lower()):
        sys.exit(f"Possible credential in {name!r}. Remove it before sharing.")


def git(*args):
    return subprocess.check_output(["git", *args])


def check_trees(trees):
    blobs = {}
    paths = set()
    for tree in set(trees):
        for entry in git("ls-tree", "-rz", tree).split(b"\0"):
            if not entry:
                continue
            meta, path = entry.split(b"\t", 1)
            mode, kind, oid = meta.split()
            if kind != b"blob" or mode == b"120000":
                sys.exit(f"Unexpected link or submodule: {path!r}")
            blobs[oid] = path
            paths.add(path)

    # Also reject forced additions and renames of previously checked content.
    if paths:
        result = subprocess.run(
            ["git", "check-ignore", "--no-index", "--stdin", "-z"],
            input=b"\0".join(paths) + b"\0", stdout=subprocess.PIPE,
        )
        if result.returncode == 0:
            blocked = result.stdout.split(b"\0", 1)[0]
            sys.exit(f"Refusing to share ignored file {blocked!r}")
        if result.returncode != 1:
            result.check_returncode()
    for oid, path in blobs.items():
        check(os.fsdecode(path), git("cat-file", "blob", oid))


def check_history(tips):
    if not tips:
        return
    # Inspect ancestors too, including credentials deleted in later commits.
    trees = []
    for tip in tips:
        git("rev-parse", "--verify", tip + "^{commit}")
        if git("cat-file", "-t", tip).strip() == b"tag":
            check(tip, git("cat-file", "tag", tip))
    for commit in git("rev-list", *tips).splitlines():
        data = git("cat-file", "commit", commit)
        check(commit, data)
        trees.append(data.splitlines()[0].split()[1])
    check_trees(trees)


def prepare(contents):
    assets = Path("Assets")
    resources = contents / "Resources"
    resources.mkdir()
    if assets.is_symlink() or Path("Sources").is_symlink():
        sys.exit("Refusing linked build directories")

    def read(path):
        if path.is_symlink() or not path.is_file():
            sys.exit(f"Expected a regular file at {path}")
        data = path.read_bytes()
        check(str(path), data)
        return data

    for source in Path("Sources").glob("*.swift"):
        read(source)
    (contents / "Info.plist").write_bytes(read(Path("Info.plist")))
    for name in ("LICENSE", "THIRD-PARTY.md"):
        (resources / name).write_bytes(read(Path(name)))
    for name in ("Vesper.icns", "architecture.json", "places.json", "affinity.json", "feature.json", "index.json",
                 "locations.json", "mexico.json", "more.json", "movements.json", "museums.json", "traits.json"):
        (resources / name).write_bytes(read(assets / name))
    if os.environ.get("VESPER_ONLINE_ONLY") == "1" or not any(assets.glob("*.jpg")):
        return
    # Work.cover uses column 11 of the featured catalog for each preview.
    for row in json.loads((resources / "feature.json").read_bytes()):
        if not re.fullmatch(r"[A-Za-z0-9_-]+", row[11]):
            sys.exit("Invalid preview name in feature.json")
        name = row[11] + ".jpg"
        (resources / name).write_bytes(read(assets / name))
    for building in json.loads((resources / "architecture.json").read_bytes())["buildings"]:
        for view in building["views"]:
            if view.get("bundled") is True:
                if type(view["page"]) is not int or view["page"] <= 0:
                    sys.exit("Invalid preview page in architecture.json")
                name = f'photo-{view["page"]}.jpg'
                (resources / name).write_bytes(read(assets / name))


if __name__ == "__main__":
    action = sys.argv[1]
    if action == "prepare":
        prepare(Path(sys.argv[2]))
    elif action == "binary":
        check("Vesper executable", Path(sys.argv[2]).read_bytes())
    elif action == "staged":
        check_trees([git("write-tree").strip()])
    elif action == "push":
        tips = [line.split()[1] for line in sys.stdin]
        check_history([tip for tip in tips if tip.strip("0")])
    elif action == "history":
        check_history(sys.argv[2:] or ["HEAD"])
    else:
        sys.exit("Expected prepare, binary, staged, push or history")
