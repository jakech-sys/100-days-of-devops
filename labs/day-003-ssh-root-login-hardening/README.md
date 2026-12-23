# Day 003: SSH Hardening — Disable Direct Root Login

**Date:** 2026-12-23  
**Domain:** Linux administration / SSH security / service management  
**Status:** Verified — passed KodeKloud validation

## Objective

Disable direct SSH login as `root` on all three application servers in the Stratos Datacenter. Apply the updated configuration to the running SSH service on each server without unnecessarily disrupting administrative access.

### Acceptance criteria

- Configure `PermitRootLogin no` on `stapp01`, `stapp02`, and `stapp03`.
- Apply the updated configuration to the running SSH service on each server.
- Verify the effective policy and service health, and pass automated lab validation.

## Environment

| Component | Value |
| --- | --- |
| Learning platform | KodeKloud Engineer |
| Datacenter | Stratos |
| Organization | xFusionCorp Industries |
| Operating system | Linux (distribution/version not independently recorded) |
| Jump host / user | `jump-host` / `thor` |
| App Server 1 / administrator | `stapp01` / `tony` |
| App Server 2 / administrator | `stapp02` / `steve` |
| App Server 3 / administrator | `stapp03` / `banner` |
| SSH server configuration | `/etc/ssh/sshd_config` |
| Service | `sshd` |
| Tools | SSH, `sudo`, `grep`, `cp`, `ls`, `cat`, `vi`, `sshd`, `systemctl` |

## Implementation

I restarted the lab to work through the process from a clean environment. The implementation below documents the guided work on App Server 1 and the same approach used for the remaining servers. I learned the commands individually rather than using an automation script.

### 1. Connect and confirm the target

From the jump host:

```bash
ssh tony@stapp01
```

I accepted the presented SSH host key and authenticated as `tony`. In production, an unfamiliar host key fingerprint should be independently verified before acceptance.

```bash
whoami
hostname
```

Observed output:

```text
tony
stapp01
```

These checks confirm the identity and machine before any changes are made.

### 2. Inspect the existing SSH configuration

```bash
sudo grep -in PermitRootLogin /etc/ssh/sshd_config
```

Observed output:

```text
40:#PermitRootLogin prohibit-password
90:# the setting of "PermitRootLogin without-password".
131:PermitRootLogin yes
```

`grep` searches text, `-i` ignores case, and `-n` prints line numbers. Lines starting with `#` are comments. The active instruction on line 131 permitted direct root login, subject to authentication and other policies.

### 3. Back up the configuration

```bash
sudo cp -a /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
ls -l /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
```

Observed output:

```text
-rw------- 1 root root 3687 Jul 10 2024 /etc/ssh/sshd_config
-rw------- 1 root root 3687 Jul 10 2024 /etc/ssh/sshd_config.bak
```

`cp -a` copies the original file while preserving its attributes, including ownership, permissions and timestamps. `ls -l` displays metadata and confirms that the backup exists. Both files were owned by root and had mode `600` (read/write for the owner only).

I inspected the backup using:

```bash
sudo cat /etc/ssh/sshd_config.bak
```

The backup contained the original `PermitRootLogin yes` directive and an `Include /etc/ssh/sshd_config.d/*.conf` instruction. The include is relevant because additional files can influence SSH's effective settings.

### 4. Edit the original configuration

```bash
sudo vi /etc/ssh/sshd_config
```

Inside `vi`, I searched for `/PermitRootLogin`, navigated to the active line, used `cc` to replace the line, and entered the new directive:

```text
PermitRootLogin no
```

I returned to normal mode and saved and exited with `:wq!`. A normal `:wq` is usually sufficient; the force option is not ordinarily necessary.

The intended change was:

```diff
-PermitRootLogin yes
+PermitRootLogin no
```

This blocks direct root SSH authentication, including public-key authentication. It does not delete the root account or prohibit authorized administrators from using `sudo` after logging in with their individual accounts.

### 5. Confirm the saved setting and validate the configuration

```bash
sudo grep -in PermitRootLogin /etc/ssh/sshd_config
```

Observed output:

```text
40:#PermitRootLogin prohibit-password
90:# the setting of "PermitRootLogin without-password".
131:PermitRootLogin no
```

Before applying the new configuration, I tested it:

```bash
sudo sshd -t
echo $?
```

`sshd -t` returned no output, and the immediately following exit status was `0`. This confirmed that the configuration test completed successfully.

I then checked the effective global configuration:

```bash
sudo sshd -T | grep -in PermitRootLogin
```

Observed output:

```text
15:permitrootlogin no
```

The uppercase `-T` displays effective configuration; lowercase `-t` tests validity. The pipe passes the generated text to `grep`. The number `15` is the line in the generated output, not the original file.

### 6. Apply the change

```bash
sudo systemctl reload sshd
```

The command completed without a reported error. Reloading requests the running SSH daemon to reread its configuration. It is generally less disruptive than stopping and starting the service.

### 7. Repeat for the remaining servers

The same inspect, back up, edit, validate, reload and verify workflow was used for the remaining targets. From the jump host, the connection commands are:

```bash
ssh steve@stapp02
ssh banner@stapp03
```

These are separate connections, not a single command sequence to paste into an active remote session. I returned to the jump host between servers. The submitted screenshot shows a session on `stapp02` and the implementation on `stapp03`; the complete `stapp02` command transcript was not retained in the supplied evidence.

## Verification

### App Server 1

After reload, I ran:

```bash
systemctl is-active sshd
sudo sshd -T | grep -in PermitRootLogin
echo $?
```

Observed results, in command order:

```text
active
15:permitrootlogin no
0
```

### App Server 3

The retained terminal screenshot shows the following checks and results:

| Check | Observed result |
| --- | --- |
| `whoami` | `banner` |
| `sudo sshd -t` followed by `echo $?` | No reported errors; `0` |
| `sudo sshd -T` filtered for `permitrootlogin` | `15:permitrootlogin no` |
| `sudo systemctl reload sshd` | No reported error |
| `sudo systemctl is-active sshd` | `active` |
| `exit` | Returned to jump host |

### Automated validation

| Server | Evidence | Result |
| --- | --- | --- |
| `stapp01` | Terminal transcript and overall platform validation | Passed |
| `stapp02` | Overall platform validation; complete per-server transcript not retained | Passed (platform) |
| `stapp03` | Terminal screenshot and overall platform validation | Passed |

KodeKloud displayed: "You have successfully completed the challenge." The overall lab passed. No numeric score was displayed in the provided evidence.

A separate fresh administrator-login test and a direct root-login denial test were discussed, but their results were not independently recorded. `sshd -T` derives effective configuration from the files; it does not directly inspect the running daemon's memory. In production, connection-specific `Match` rules and new administrator connectivity should also be verified before closing the recovery session.

## Evidence

![Day 003 - App Server 3 SSH configuration and service verification](screenshots/01-verification.png)

![Day 003 - Successful KodeKloud challenge validation](screenshots/02-lab-completed.png)

The screenshots have been cropped to the relevant lab panels. Internal IP, host key fingerprint, lab reference ID, browser/desktop details and the desktop notification have been removed or obscured. The visible verification results are unchanged. The terminal screenshot does not include complete evidence for all three servers.

## Troubleshooting

| Incident | Diagnosis and correction |
| --- | --- |
| Credential entered at the SSH host authenticity prompt | Confused host verification with password authentication. Accepted the expected host key at the proper prompt, then authenticated at the password prompt. The exposed credential is omitted from this documentation. A real exposed credential should be rotated. |
| `cat` returned `Permission denied` | The backup retained root ownership and mode `600`. Inspected metadata using `ls -l` and read the file with authorized `sudo cat`, without weakening permissions. |
| `No such file or directory` | Mistyped `/etc.ssh/` instead of `/etc/ssh/`. Corrected the filesystem path. |
| `grep` returned no output and exit status `1` | Searched the output of `sshd -T` for the configuration file path instead of `PermitRootLogin`. Corrected the search pattern and obtained `permitrootlogin no` with exit status `0`. |
| SSH hostname resolution error | Used `#` instead of `@` between the username and hostname. Returned to the jump host and connected with `ssh banner@stapp03`. |

The lab was restarted during learning to simplify the process. The final attempt passed; the restart was not a recorded automated validation failure.

## Engineering takeaways

- **SSH security:** Use individual administrative accounts and authorized privilege escalation rather than direct root SSH login. This reduces privileged remote exposure and can improve accountability.
- **Client and server:** `ssh` initiates connections; `sshd` receives them and applies server-side policy.
- **File permissions:** `rw-------` means the owner can read and write the file; group and others have no access through ordinary mode bits. File metadata can be visible even when file contents are protected.
- **Configuration management:** Inspect the current state, preserve a backup, edit only the required setting, test and review the result, apply it, and verify the service.
- **Validation vs. runtime:** A saved configuration, a valid effective policy, and an active service are distinct checks. Reloading connects the configuration change to the running service.
- **Command composition:** Pipes pass command output to another command. Exit status `0` usually signals success; for `grep`, `1` means no matches and `2` usually indicates an error.
- **Recovery:** Keep a working administrative connection open while testing a new one. A backup provides a recovery path; restoring it and reloading would be a rollback, not an action performed in the final lab attempt.
- **Multiple servers:** Apply the change one server at a time and confirm each result to reduce the impact of mistakes.

### Reusable workflow

Connect → Inspect → Back up → Configure → Validate → Apply → Verify.

## References

- [KodeKloud 100 Days of DevOps](https://kodekloud.com/100-days-of-devops)
- [OpenSSH server configuration — sshd_config(5)](https://man.openbsd.org/sshd_config)
- [OpenSSH daemon — sshd(8)](https://man.openbsd.org/sshd)
- [systemctl — systemd manual](https://www.freedesktop.org/software/systemd/man/latest/systemctl.html)

*Documentation based on my actual lab execution and platform result, with AI-assisted explanations and editing.*
