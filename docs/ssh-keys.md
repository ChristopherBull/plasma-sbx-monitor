# Fixing SSH logins

The widget logs in to other computers with your SSH key and can't type its passphrase. When a computer refuses the login, the popup says why and suggests a fix. This page covers each one.

## SSH key locked

Your key has a passphrase, and your SSH agent isn't holding the unlocked key, usually because you've just logged in or restarted. Press **Unlock…** in the popup, or run this with your key's path:

```bash
ssh-add ~/.ssh/id_ed25519
```

The popup updates by itself within a few seconds. The key stays unlocked until you log out.

### Unlock your key at login

KWallet can keep the passphrase and unlock the key each time you log in.

1. Install `ksshaskpass`, the KDE window that asks for a passphrase. The package has that name on Arch, Debian, Ubuntu and Fedora.
2. Create `~/.config/autostart/ssh-add.desktop` with the lines below. If your key isn't one of the default names, such as `~/.ssh/id_ed25519`, add its full path after `ssh-add`.

   ```ini
   [Desktop Entry]
   Type=Application
   Name=Unlock SSH key
   Exec=env SSH_ASKPASS=/usr/bin/ksshaskpass SSH_ASKPASS_REQUIRE=force ssh-add
   ```

3. Log out and back in. Enter the passphrase when asked, and tick the box to remember it.

Anyone who can open your wallet can then use the key, so give the wallet a password.

## No SSH agent running

An SSH agent holds unlocked keys. Many systems start one with Plasma. If yours doesn't, OpenSSH usually comes with a service for it:

```bash
systemctl --user enable --now ssh-agent.service
```

If the popup still says that no agent is running, Plasma doesn't know the agent's address. Find it with `systemctl --user cat ssh-agent.service`, then put it in `~/.config/environment.d/ssh-agent.conf` and log out and back in. On Arch, for example:

```text
SSH_AUTH_SOCK=${XDG_RUNTIME_DIR}/ssh-agent.socket
```

An agent started from a shell's own config, such as `~/.bashrc`, works in terminals but not in Plasma.

## SSH agent turned off

`IdentityAgent none` in `~/.ssh/config` applies to this computer, so SSH ignores your agent. Remove it for this host, or use a key without a passphrase that can [only list sandboxes](remote-hosts.md#a-key-that-can-only-list-sandboxes).

## No SSH key found

If a password manager holds your keys, unlock it and check that its SSH agent is on. If you have no key yet, create one and copy it to the other computer:

```bash
ssh-keygen -t ed25519
ssh-copy-id HOST
```

## SSH key refused

Your key is ready, but the other computer doesn't accept it. Add it with `ssh-copy-id HOST`, which needs another way to log in, such as a password. If that computer already has your key, `ssh -v HOST` shows which keys SSH offers. Check that the user name and `IdentityFile` in `~/.ssh/config` are right.
