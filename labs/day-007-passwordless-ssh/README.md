# Day 007: Passwordless SSH Authentication Across Application Servers

**Date:** 2026-12-28  
**Domain:** Linux administration / SSH / authentication / infrastructure automation  
**Status:** Passed - passwordless SSH was verified to all three application servers and KodeKloud displayed a successful completion result.

## Objective

Configure the `thor` account on the jump host to authenticate to the three Stratos Datacenter application servers using SSH public-key authentication, without being prompted for each remote account's password.

The required source and destination accounts were:

| Source | Destination | Remote account |
| --- | --- | --- |
| `thor@jump-host` | `stapp01` | `tony` |
| `thor@jump-host` | `stapp02` | `steve` |
| `thor@jump-host` | `stapp03` | `banner` |

Acceptance criteria:

- Generate or use an SSH key pair owned by `thor` on the jump host.
- Install the public key in each destination account's `authorized_keys` file.
- Keep the private key on the jump host.
- Verify that all three SSH connections succeed without interactive password prompts.

## Environment

| System | Hostname | Account |
| --- | --- | --- |
| Jump host | `jump-host` | `thor` |
| App Server 1 | `stapp01` | `tony` |
| App Server 2 | `stapp02` | `steve` |
| App Server 3 | `stapp03` | `banner` |

The work was performed from the KodeKloud jump host. The key-generation output identified the key type as Ed25519 and saved the key pair under `/home/thor/.ssh/`.

## Technical concepts

### SSH key-based authentication

SSH public-key authentication uses a mathematically related key pair:

- **Private key:** `~/.ssh/id_ed25519`. It remains on the jump host and must be protected.
- **Public key:** `~/.ssh/id_ed25519.pub`. It can be installed on remote accounts that should accept authentication from the matching private key.

The remote account stores authorized public keys in its `~/.ssh/authorized_keys` file. During authentication, the SSH client proves possession of the private key; the private key is not copied to the server.

### `ssh-keygen` and `ssh-copy-id`

- `ssh-keygen` creates the SSH key pair.
- `ssh-copy-id` installs a selected public key on a remote account. It normally uses an existing authentication method, such as the remote account password, for the initial installation.
- `BatchMode=yes` tells the SSH client not to request interactive passwords, passphrases, or host-key confirmation. It is useful for testing unattended connections, but it does not create keys or configure authentication by itself.

### Host-key verification

On first connection, SSH displayed the remote server's host-key fingerprint and asked whether to trust the host. The lab host keys were accepted during the exercise. In production, verify host-key fingerprints through a trusted channel before accepting them; do not blindly trust an unexpected host key.

## Implementation

### 1. Verify the source identity and inspect the SSH directory

Commands executed on the jump host:

```bash
whoami
hostname
ls -la ~/.ssh
```

Observed results:

```text
thor
jump-host
ls: cannot access '/home/thor/.ssh': No such file or directory
```

The default `.ssh` directory did not exist for `thor`, so there was no default key pair available to reuse at that location.

### 2. Generate an Ed25519 key pair

```bash
ssh-keygen -t ed25519
```

The default file location was accepted. The tool created the `.ssh` directory and saved:

```text
/home/thor/.ssh/id_ed25519
/home/thor/.ssh/id_ed25519.pub
```

For this lab's unattended SSH requirement, the key passphrase was left empty. This allows the key to be used by non-interactive automation without an agent unlocking it. For production use, an unencrypted private key requires careful filesystem permissions, restricted account access, secure storage, rotation, and monitoring. Prefer a managed key or secret-management approach appropriate to the environment.

### 3. Install the public key on App Server 1

The first attempt used an incorrect path:

```bash
ssh-copy-id -i /.ssh/id_ed25519.pub tony@stapp01
```

Observed error:

```text
ERROR: failed to open ID file '/.ssh/id_ed25519.pub': No such file or directory
```

The path began at the filesystem root. The key was actually in `thor`'s home directory. I corrected the command:

```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub tony@stapp01
```

After accepting the lab host key and entering Tony's password for this initial installation, the command reported:

```text
Number of key(s) added: 1
```

I then opened an SSH session with `ssh tony@stapp01` and returned to the jump host with `exit` without being prompted for Tony's password.

### 4. Install the public key on App Server 2

```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub steve@stapp02
```

After the initial host-key confirmation and Steve's password, the command reported:

```text
Number of key(s) added: 1
```

I tested `ssh steve@stapp02`; it opened Steve's remote shell without asking for the account password. I then exited back to the jump host.

### 5. Install the public key on App Server 3

The first attempt contained a path typo:

```bash
ssh-copy-id -i ~/ssh/id_ed25519.pub banner@stapp03
```

Observed error:

```text
ERROR: failed to open ID file '/home/thor/ssh/id_ed25519.pub': No such file or directory
```

The hidden directory is named `.ssh`, with a leading dot. I corrected the command:

```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub banner@stapp03
```

After the initial host-key confirmation and Banner's password, the command reported:

```text
Number of key(s) added: 1
```

I tested `ssh banner@stapp03`; it opened Banner's remote shell without asking for the account password. I then exited back to the jump host.

### 6. Verify all three connections in non-interactive mode

From `thor@jump-host`, I ran these commands:

```bash
ssh -o BatchMode=yes tony@stapp01 'hostname && whoami'
ssh -o BatchMode=yes steve@stapp02 'hostname && whoami'
ssh -o BatchMode=yes banner@stapp03 'hostname && whoami'
```

Observed output:

```text
stapp01
tony
stapp02
steve
stapp03
banner
```

Each command completed without an interactive password prompt and returned the expected hostname and remote username. This verifies the intended key-based authentication path for all three accounts. KodeKloud also displayed its successful challenge-completion screen.

## Verification

| Verification | App Server 1 | App Server 2 | App Server 3 |
| --- | --- | --- | --- |
| Public key installation reported one key added | Passed | Passed | Passed |
| Interactive SSH opened without remote password prompt | Passed | Passed | Passed |
| `BatchMode=yes` test completed | Passed | Passed | Passed |
| Expected hostname returned | `stapp01` | `stapp02` | `stapp03` |
| Expected remote account returned | `tony` | `steve` | `banner` |

The KodeKloud success screen confirmed that the challenge was accepted.

## Evidence

The screenshots are selected from the actual lab captures. Internal IP addresses, SSH host-key fingerprints, the local public-key fingerprint, and the lab reference ID have been redacted. No private-key contents are included.

### Key generation and App Server 1

![Thor generates an Ed25519 key pair and installs the public key for Tony](screenshots/01-key-generation-and-app1.png)

### App Server 2 and App Server 3 key distribution

![Public key installation for Steve and Banner, including the corrected path for Banner](screenshots/02-app2-and-app3-key-distribution.png)

### Non-interactive verification of all three servers

![BatchMode SSH checks return the expected hostname and username for all three servers](screenshots/03-batchmode-verification.png)

### KodeKloud completion

![KodeKloud successful challenge completion](screenshots/04-kodekloud-completion.png)

## Troubleshooting

### Issue 1: The `.ssh` directory did not exist

**Observed:** `ls -la ~/.ssh` returned `No such file or directory`.

**Cause:** Thor did not yet have the default SSH directory and key pair.

**Resolution:** `ssh-keygen -t ed25519` created the `.ssh` directory and generated the key pair.

### Issue 2: Incorrect public-key path for App Server 1

**Observed:** `ssh-copy-id` could not open `/.ssh/id_ed25519.pub`.

**Cause:** The path pointed to `/.ssh` at the filesystem root instead of Thor's home directory.

**Resolution:** Used `~/.ssh/id_ed25519.pub`.

### Issue 3: Incorrect public-key path for App Server 3

**Observed:** `ssh-copy-id` could not open `/home/thor/ssh/id_ed25519.pub`.

**Cause:** The leading dot was missing from `.ssh`.

**Resolution:** Used `~/.ssh/id_ed25519.pub`.

### Initial password prompts

`ssh-copy-id` requested each remote account's password during the initial public-key installation. This was expected: the command needed an existing way to authenticate before adding the public key. Subsequent SSH connections did not request those remote passwords.

## Engineering takeaways

- Generate keys as the account that will initiate automated SSH connections. Here, that account was `thor` on the jump host.
- Keep the private key on its source system. Distribute only the public key.
- Use `ssh-copy-id` to add a public key to the intended remote account's `authorized_keys` file.
- Test every destination independently; successful access to one server does not prove access to the others.
- `BatchMode=yes` is useful for automation checks because it fails rather than waiting for interactive password or passphrase input.
- Host-key verification is separate from user authentication. Trust remote host keys only after verifying their fingerprints through a trusted source.
- Passwordless SSH removes repeated password entry; it does not remove authentication or authorization controls.
- A shared jump-host key creates a trust relationship with each destination account. Protect and rotate the private key, limit who can use it, and consider more constrained credentials for production automation.

## References

- [OpenSSH `ssh` manual](https://man.openbsd.org/ssh)
- [OpenSSH `ssh-keygen` manual](https://man.openbsd.org/ssh-keygen)
- [OpenSSH `ssh-copy-id` manual](https://man7.org/linux/man-pages/man1/ssh-copy-id.1.html)
- [OpenSSH `sshd` manual](https://man.openbsd.org/sshd)
