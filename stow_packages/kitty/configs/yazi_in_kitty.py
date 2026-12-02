"""Open a remote directory in a local yazi, mounted via sshfs.

The yazi counterpart to `kitten edit-in-kitty`. Loaded as a kitty watcher
(`watcher yazi_in_kitty.py` in kitty.conf). A remote shell triggers it by
setting a user variable with an escape code:

    printf '\\e]1337;SetUserVar=yazi_in_kitty=%s\\a' "$(printf %s /remote/path | base64)"

The remote only supplies the path. The host is taken from the `kitten ssh ...`
process running locally in that window, and an overlay on top of that window
mounts it via sshfs and starts yazi in the given path.

While yazi runs, the remote shell waits for status lines (dir changes, final
cd) which sshfs-open.sh types into this window, see `y` in .bashrc.
"""

import os
from typing import Any

from kittens.ssh.utils import get_connection_data
from kitty.boss import Boss
from kitty.window import Window

USER_VAR = "yazi_in_kitty"
SCRIPT = os.path.expanduser("~/.config/yazi/scripts/sshfs-open.sh")


def on_set_user_var(boss: Boss, window: Window, data: dict[str, Any]) -> None:
    if data["key"] != USER_VAR or not data["value"]:
        return

    def error(msg: str) -> None:
        window.write_to_child(b"x\n")  # release the waiting remote shell
        boss.show_error("yazi-in-kitty", msg)

    remote_path = data["value"]
    if not remote_path.startswith("/"):
        return error(f"Expected an absolute remote path, got: {remote_path}")

    conn = get_connection_data(window.ssh_kitten_cmdline(), window.cwd_of_child or "")
    if conn is None:
        return error("This window is not running the ssh kitten")

    cmd = [SCRIPT]
    if conn.port:
        cmd += ["-p", str(conn.port)]
    if conn.identity_file:
        cmd += ["-i", conn.identity_file]
    cmd += ["--", conn.hostname, remote_path]

    boss.call_remote_control(
        window,
        (
            "launch",
            # Same as edit-in-kitty: cover the ssh window until yazi exits
            "--type=overlay",
            f"--title=yazi {conn.hostname}",
            f"--cwd={os.path.expanduser('~')}",
            # Where the script sends yazi's dir changes, see sshfs-open.sh
            f"--env=YAZI_IN_KITTY_WINDOW={window.id}",
            *cmd,
        ),
    )
