#!/usr/bin/env python3
"""One remote, fast-forward-only work ledger. No checkout or index updates."""
import argparse
import datetime
import json
from pathlib import PurePosixPath
import subprocess
import sys
import uuid

REF = "refs/heads/swarm/claims"
FILE = "claims.json"


def git(*args, data=None):
    result = subprocess.run(["git", *args], input=data, text=True, encoding="utf8",
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or "Git command failed")
    return result.stdout.strip()


def remote_head():
    line = git("ls-remote", "--refs", "origin", REF)
    return line.split()[0] if line else ""


def read_ledger(head):
    if not head:
        return {}
    git("fetch", "--no-tags", "--no-write-fetch-head", "origin", REF)
    if git("ls-tree", "--name-only", head) != FILE:
        raise RuntimeError("Unexpected ledger branch contents. Check origin/swarm/claims.")
    return json.loads(git("show", head + ":" + FILE))


def scope(value):
    p = PurePosixPath(value.replace("\\", "/"))
    if (not p.parts or p.is_absolute() or ".." in p.parts or
            any(c in value for c in "*?[]:\n\r") or p.parts[0].lower() == ".git"):
        raise ValueError("Use an exact repository-relative path, without wildcards.")
    return str(p)


def overlaps(left, right):
    a, b = left.casefold() + "/", right.casefold() + "/"
    return a.startswith(b) or b.startswith(a)


def apply_action(ledger, args, branch):
    if args.action == "release":
        item = ledger.get(args.task)
        if not item or (item["worker"], item["branch"]) != (args.worker, branch):
            raise ValueError("Release requires the recorded worker and branch.")
        del ledger[args.task]
        return
    paths = sorted(set(map(scope, args.path)))
    for key, item in ledger.items():
        if (key.casefold() == args.task.casefold() or
                any(overlaps(a, b) for a in paths for b in item["paths"])):
            raise ValueError("Already claimed: " + key + " " + json.dumps(item, ensure_ascii=False))
    ledger[args.task] = dict(worker=args.worker, branch=branch, paths=paths,
                             utc=datetime.datetime.now(datetime.timezone.utc).isoformat())


def update(args):
    if args.action == "list":
        print(json.dumps(read_ledger(remote_head()), ensure_ascii=False, indent=2))
        return
    branch = git("branch", "--show-current")
    if branch in ("", "main", "swarm/claims"):
        raise ValueError("Use a named work branch.")
    if not all(v.strip() and v.isprintable() for v in (args.task, args.worker)):
        raise ValueError("Provide a printable task ID and worker name.")
    for _ in range(5):
        old = remote_head()
        ledger = read_ledger(old)
        apply_action(ledger, args, branch)
        text = json.dumps(ledger, indent=2, ensure_ascii=False, sort_keys=True) + "\n"
        blob = git("hash-object", "-w", "--stdin", data=text)
        tree = git("mktree", data=f"100644 blob {blob}\t{FILE}\n")
        parents = ["-p", old] if old else []
        action = f"{args.action} {args.task} by {args.worker}"
        # Distinct sibling commits ensure even simultaneous identical claims contend.
        commit = git("commit-tree", tree, *parents, data=action + "\n\n" + uuid.uuid4().hex + "\n")
        try:
            git("push", "origin", commit + ":" + REF)
        except RuntimeError:
            current = remote_head()
            if current == old:
                raise
            if current != commit:
                continue
        print(f"OK {action} ({commit[:10]})")
        return
    raise RuntimeError("Ledger changed repeatedly. Retry before editing.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("list")
    for command in ("claim", "release"):
        sub = commands.add_parser(command)
        sub.add_argument("task")
        sub.add_argument("worker")
        if command == "claim":
            sub.add_argument("path", nargs="+")
    try:
        update(parser.parse_args())
    except (ValueError, RuntimeError, KeyError) as exc:
        sys.exit(str(exc))
