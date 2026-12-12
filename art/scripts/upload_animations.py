"""Publish exported animations to Roblox, owned by the game's GROUP (Open Cloud Assets API).

    python art/scripts/upload_animations.py art/animations/Fail_Deadlift_1.rbxmx art/animations/Fail_Deadlift_2.rbxmx

Each file is an .rbxmx holding one KeyframeSequence (art/scripts/fail_animations.py exports them). Roblox takes
animations only in the binary .rbxm form, so each is first built into one with Rojo, in a temporary folder.
Prints one line per file, "<name> rbxassetid://<number>", to paste into
src/shared/Config/StationAnimationConfig.luau.

Every run publishes NEW assets; nothing checks for an earlier upload, except:

    python art/scripts/upload_animations.py --ids <ids file> <files or folders ...>

for a big batch: names already in the ids file are skipped, each new line is written into it as soon as it is up, and a
file that fails is tried twice more and then left for the next run (so a broken connection loses nothing). The API key is handled as in
upload_group_images.py: read from outside the repo, sent only to apis.roblox.com, never printed.
"""
import json
import subprocess
import sys
import tempfile
import threading
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from upload_group_images import API, GROUP_ID, read_key, request  # noqa: E402


def to_rbxm(path, folder):
    """Builds the .rbxmx at `path` into an .rbxm in `folder` and returns its path."""
    project = Path(folder) / f"{path.stem}.project.json"
    project.write_text(json.dumps({"name": path.stem, "tree": {"$path": str(path.resolve())}}), encoding="utf-8")
    output = Path(folder) / f"{path.stem}.rbxm"
    subprocess.run(["rojo", "build", str(project), "-o", str(output)], check=True, capture_output=True)
    return output


def upload(path, key):
    meta = {
        "assetType": "Animation",
        "displayName": path.stem[:50],
        "description": "Animation for Powerlifting: Road to Elite",
        "creationContext": {"creator": {"groupId": GROUP_ID}},
    }
    boundary = uuid.uuid4().hex
    body = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n{json.dumps(meta)}\r\n"
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{path.name}\"\r\n"
        f"Content-Type: model/x-rbxm\r\n\r\n"
    ).encode() + path.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    op = request(f"{API}/assets", key, body, f"multipart/form-data; boundary={boundary}")
    op_id = op.get("operationId") or op.get("path", "").split("/")[-1]
    for _ in range(90):
        if op.get("done"):
            if "response" not in op:
                sys.exit(f"Upload of {path} failed: {op.get('error')}")
            return "rbxassetid://" + str(op["response"]["assetId"])
        time.sleep(2)
        op = request(f"{API}/operations/{op_id}", key)
    sys.exit(f"Upload of {path} did not finish in time")


def batch(paths, ids, key, workers=4):
    have = {line.split()[0] for line in ids.read_text(encoding="utf-8").splitlines() if line.strip() and line[0] != "#"}
    todo, lock, failed = [p for p in paths if p.stem not in have], threading.Lock(), []
    print(f"{len(paths)} files, {len(paths) - len(todo)} already uploaded, {len(todo)} to go", flush=True)

    def one(path):
        for attempt in range(3):
            try:
                with tempfile.TemporaryDirectory() as folder:
                    line = f"{path.stem} {upload(to_rbxm(path, folder), key)}"
                with lock:
                    with open(ids, "a", encoding="utf-8", newline="\n") as f:
                        f.write(line + "\n")
                    print(line, flush=True)
                return
            except (Exception, SystemExit) as error:          # (upload() leaves with sys.exit)
                print(f"{path.stem}: try {attempt + 1} failed: {str(error)[:200]}", flush=True)
                time.sleep(5 * (attempt + 1))
        failed.append(path.stem)
    with ThreadPoolExecutor(workers) as pool:
        list(pool.map(one, todo))
    print(f"DONE: {len(todo) - len(failed)} uploaded, {len(failed)} failed {failed}")
    return 1 if failed else 0


def main(argv):
    if not argv:
        sys.exit(__doc__)
    ids = None
    if argv[0] == "--ids":
        ids, argv = Path(argv[1]), argv[2:]
    paths = []
    for name in argv:
        paths += sorted(Path(name).glob("*.rbxmx")) if ids and Path(name).is_dir() else [Path(name)]
    for path in paths:
        if not path.is_file() or path.suffix.lower() != ".rbxmx":
            sys.exit(f"Not an .rbxmx file: {path}")
    key = read_key()
    if ids:
        return batch(paths, ids, key)
    with tempfile.TemporaryDirectory() as folder:
        for path in paths:
            print(path.stem, upload(to_rbxm(path, folder), key), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
