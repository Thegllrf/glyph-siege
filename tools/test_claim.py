"""Exercise the real claim command against a disposable bare Git remote."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import subprocess
import sys

SCRIPT = Path(__file__).resolve().with_name("claim.py")


def run(folder, *args):
    return subprocess.run(args, cwd=folder, text=True, capture_output=True)


def worker(folder, *args):
    return run(folder, sys.executable, str(SCRIPT), *args)


def test_claim():
    with TemporaryDirectory() as folder:
        root = Path(folder)
        assert run(root, "git", "init", "--bare", "remote.git").returncode == 0
        clients = [root / str(i) for i in range(2)]
        for client in clients:
            client.mkdir()
            for args in [["init", "-b", "feature"], ["config", "user.name", "test"],
                         ["config", "user.email", "tester@example.invalid"],
                         ["config", "commit.gpgsign", "false"],
                         ["remote", "add", "origin", str(root / "remote.git")]]:
                assert run(client, "git", *args).returncode == 0
        with ThreadPoolExecutor(max_workers=2) as pool:
            jobs = [pool.submit(worker, client, "claim", "t" + str(i), "w" + str(i), path)
                    for i, (client, path) in enumerate(zip(clients, ["game/wave", "game/WAVE/drone.gd"]))]
            results = [j.result() for j in jobs]
            assert sum(r.returncode == 0 for r in results) == 1, results
            assert sum("Already claimed" in r.stderr for r in results) == 1, results
            winner = next(i for i, r in enumerate(results) if not r.returncode)
            task, name = "t" + str(winner), "w" + str(winner)
            assert worker(clients[0], "claim", task, "new", "docs").returncode
            assert worker(clients[0], "release", task, "wrong").returncode
            assert worker(clients[0], "claim", "bad", "x", "../x").returncode
            assert worker(clients[winner], "release", task, name).returncode == 0
            jobs = [pool.submit(worker, client, "claim", path, "worker", path)
                    for client, path in zip(clients, ["game/shot", "game/shotgun"])]
            assert all(job.result().returncode == 0 for job in jobs)
        assert len(json.loads(worker(clients[0], "list").stdout)) == 2
        for client in clients:
            assert run(client, "git", "status", "--porcelain").stdout == ""
    print("Claim race, disjoint writes, ownership, validation and clean worktrees passed.")


if __name__ == "__main__":
    test_claim()
