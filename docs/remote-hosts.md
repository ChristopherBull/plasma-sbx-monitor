# Securing remote hosts

The widget checks other computers by running `sbx` on them over SSH, with your own SSH settings and keys. This page lists what it already does to keep that safe, and what you can add.

## What the widget does

- **No prompts:** every check uses `BatchMode=yes`, so SSH never asks for a password or passphrase and never accepts an unknown host key. A host that would prompt is shown as an error. **Unlock…** runs `ssh-add` in a terminal, so the widget never sees your passphrase.
- **Your SSH settings apply:** the widget doesn't change host key checking or anything else from `~/.ssh/config`. It only adds time limits (`ConnectTimeout`, `ServerAliveInterval` and an overall timeout).
- **Nothing on by default:** no hosts are checked until you tick them. **Find hosts in ~/.ssh/config** reads the names after `Host` and runs `ssh -G` on each. That connects nowhere, but it does run any `Match exec` commands in your config, as the popup does each time it opens while hosts are ticked.
- **No command injection:** host names must be plain names (letters, digits, `.`, `_`, `-`, `@`, `:`) and are passed after `--`, so they can't become SSH options. Sandbox names and paths are quoted for the shell on both computers.
- **Remote output is only text:** names, paths and errors from another computer are shown as plain text, never run or rendered as markup.
- **Shared connections stay private:** with **Keep each SSH connection open** on, the connection's socket is in your private runtime folder (`$XDG_RUNTIME_DIR`) and closes a minute after the last check. Turn it off if you'd rather have no open connection between checks.

## What you can add

### A key that can only list sandboxes

Give the widget its own SSH key, and on the other computer allow that key to run only `sbx ls --json`. Even if the key is stolen, it can't open a shell, forward ports or change anything.

1. Make a key with no passphrase, used only for this:

   ```bash
   ssh-keygen -t ed25519 -f ~/.ssh/sbx-monitor -N '' -C sbx-monitor
   ```

2. On the other computer, add the public key to `~/.ssh/authorized_keys` with a forced command. Whatever the widget asks for, this key only ever lists sandboxes:

   ```text
   restrict,command="sbx ls --json" ssh-ed25519 AAAA... sbx-monitor
   ```

   Use the full path to `sbx` if it isn't on the default `PATH` there (`type -p sbx` prints it). To also allow connections only from your network, add `from="192.168.1.0/24"` (your own range) before `restrict`.

3. On this computer, add a host alias that uses the key, and add that alias in the widget's settings instead of your usual one:

   ```text
   Host dev-server-sbx
       HostName dev-server.lan
       User you
       IdentityFile ~/.ssh/sbx-monitor
       IdentitiesOnly yes
       ForwardAgent no
   ```

With this key, that computer's sandboxes can only be listed: **CPU and memory** shows "Allocation unavailable", and Start, Stop and Remove only list again, since the key can't run anything else.

### General SSH hardening

- **Check host keys:** connect once by hand and compare the fingerprint, or publish SSHFP records. Never set `StrictHostKeyChecking no` for these hosts.
- **Keys only on the server:** `PasswordAuthentication no` and `KbdInteractiveAuthentication no` in `sshd_config`, with `AllowUsers` naming only the accounts that need SSH.
- **Firewall:** allow SSH to the server only from the networks you use it from.
- **Don't forward your agent** to hosts the widget checks (`ForwardAgent no`, the default).
