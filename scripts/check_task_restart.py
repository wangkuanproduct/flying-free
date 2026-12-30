"""Exercise real TaskStore commits across a forced process restart in an isolated directory."""
import json
import os
import socket
import subprocess
import sys
import time
from pathlib import Path

from zhidian.tasks import TaskStore

SOCKET = "store.sock"


def serve():
    store = TaskStore(Path.cwd() / "tasks.sqlite")
    with socket.socket(socket.AF_UNIX) as server:
        Path(SOCKET).unlink(missing_ok=True)
        server.bind(SOCKET)
        server.listen(1)
        server.settimeout(90)
        while True:
            conn, _ = server.accept()
            with conn:
                conn.settimeout(5)
                command, *args = json.loads(conn.makefile("rb").readline(2048))
                if command == "write":
                    result = store.add(args[0]).id
                elif command == "read":
                    result = store.get(int(args[0])).title
                elif command == "stop":
                    store.close()
                    return
                elif command == "pid":
                    result = os.getpid()
                else:
                    raise ValueError(command)
                conn.sendall(str(result).encode())


def request(args):
    with socket.socket(socket.AF_UNIX) as client:
        client.settimeout(5)
        client.connect(SOCKET)
        client.sendall((json.dumps(args) + "\n").encode())
        return client.makefile("rb").read().decode()


if __name__ == "__main__":
    if sys.argv[1] == "serve":
        serve()
    elif sys.argv[1] == "start":
        worker = subprocess.Popen([sys.executable, "-I", "-B", __file__, "serve"],
                                  stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                  stderr=None, start_new_session=True)
        for _ in range(150):
            if worker.poll() is not None:
                raise SystemExit("Store worker exited early")
            try:
                if request(["pid"]) == str(worker.pid):
                    print(worker.pid)
                    break
            except (FileNotFoundError, ConnectionRefusedError):
                pass
            time.sleep(0.05)
        else:
            worker.terminate()
            raise SystemExit("Store worker failed to start")
    else:
        print(request(sys.argv[1:]))
