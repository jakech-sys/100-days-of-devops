# Day 001: Linux User Setup with a Non-Interactive Shell

**Date:** December 15, 2026  
**Domain:** Linux administration / access control  
**Status:** Completed — passed (100%); initial attempt failed due to a username mismatch

## Objective

Create a dedicated Linux account for a backup agent on App Server 3 without allowing normal interactive login shell access.

Acceptance criteria:

- The exact user `kirsty` exists on `stapp03`.
- The account is configured with a login shell that refuses normal shell access, such as `/sbin/nologin`.
- Independent verification and the platform evaluator confirm the required configuration.

## Environment

| Component | Value |
| --- | --- |
| Platform | KodeKloud Engineer |
| Operating system | Linux (distribution and version not recorded) |
| Jump host | `jump-host` |
| Jump host user | `thor` |
| Target server | App Server 3 (`stapp03`) |
| Existing remote user | `banner` |
| Required user | `kirsty` |
| User created in initial attempt | `kisty` |
| Configured login shell | `/sbin/nologin` |
| Remote access | SSH |

## Implementation

The following commands reflect the initial recorded attempt, including the misspelled username. They are not a corrected runbook. The final platform result is recorded separately below.

### 1. Identify the current environment

```bash
whoami
hostname
```

Observed output:

```text
thor
jump-host
```

`whoami` displays the effective username, and `hostname` identifies the current machine. Checking both helps prevent changes on the wrong system.

### 2. Connect to the target server

```bash
ssh banner@stapp03
```

SSH (Secure Shell) establishes an encrypted remote connection using an existing account. A jump host provides an intermediate access point to other machines.

After connecting, I confirmed the remote identity and hostname:

```bash
whoami
hostname
```

Observed output:

```text
banner
stapp03
```

### 3. Inspect existing accounts and locate the login program

```bash
id kisty
getent passwd kisty
command -v nologin
```

Observed output (`getent` returned no matching entry):

```text
id: ‘kisty’: no such user
/usr/sbin/nologin
```

- `id` retrieves user and group identifiers and group memberships.
- `getent passwd` queries the configured user account database.
- `command -v` identifies how the shell resolves a command.

I checked the misspelled username instead of the required `kirsty`. This was the first point at which the requirement mismatch could have been caught.

### 4. Attempt user creation

```bash
useradd -s /sbin/nologin kisty
```

Observed error:

```text
useradd: Permission denied.
useradd: cannot lock /etc/passwd; try again later.
```

The command lacked the administrative privileges needed to update protected account databases.

### 5. Retry with administrative privileges

```bash
sudo useradd -s /sbin/nologin kisty
```

The command returned without an error; subsequent checks confirmed account creation.

| Component | Purpose |
| --- | --- |
| `sudo` | Executes a command with authorized elevated privileges, normally as root |
| `useradd` | Creates a Linux user account |
| `-s` | Sets the account's login shell |
| `/sbin/nologin` | Refuses normal login shell access |
| `kisty` | The username supplied during this attempt (incorrect) |

No password was assigned during the recorded attempt. A system-range UID was not required, so no `-r` option was used.

## Verification

### User identity

```bash
id kisty
```

Observed output:

```text
uid=1001(kisty) gid=1001(kisty) groups=1001(kisty)
```

The account existed with UID 1001 and primary GID 1001. These identifiers are used by Linux when evaluating ownership and permissions.

### Login shell configuration

```bash
getent passwd kisty
```

Observed output:

```text
kisty:x:1001:1001::/home/kisty:/sbin/nologin
```

The seven colon-separated fields are username, password placeholder, UID, primary GID, comment, configured home directory, and login shell. The final field confirms the configured restriction. The home directory field alone does not establish that the directory exists.

### Login restriction

```bash
sudo su - kisty
```

Observed output:

```text
This account is currently not available.
```

The configured login program refused the requested login shell. I then closed the SSH session with `exit`.

### Platform validation

On the initial submission, the evaluator reported:

```text
- user 'kirsty' does not exist on App Server 3 (stapp03)
```

| Acceptance check | Result |
| --- | --- |
| Correct target host | Passed |
| Required account `kirsty` exists | Failed |
| Restricted shell for created account `kisty` | Verified |
| Login refusal for created account `kisty` | Verified |
| Initial platform validation | Failed |

The initial checks confirmed the configuration of the wrong account, not the required account.

### Final validation

After checking the task again, I confirmed that Day 1 was completed and the platform awarded a passing result of **100%**. The exact corrective commands and final terminal output were not recorded in the available evidence, so the initial attempt above is retained without alteration.

| Milestone | Result |
| --- | --- |
| Initial submission | Failed: username mismatch |
| Subsequent platform validation | Passed (100%, learner-reported) |
| Final lab status | Completed |

## Evidence

![Day 001 terminal session showing account creation, permission troubleshooting and login refusal](screenshots/01-verification.png)

The screenshot preserves the actual commands and results, including the username typo. The SSH source IP address has been redacted. No passwords are shown. The evaluator message above was supplied separately; it is not visible in this screenshot. This image documents the initial attempt, not the final passing result. No screenshot of the final result is included.

## Troubleshooting

### Incident 1: Insufficient privileges

**Symptom:** `useradd` reported permission denied and could not lock `/etc/passwd`.

**Diagnosis:** The command was run as the unprivileged remote user. Account database locking helps coordinate updates and avoid conflicting writes. The error disappeared when the command was retried with `sudo`.

**Resolution:** Used `sudo useradd -s /sbin/nologin kisty`.

**Status:** Resolved and verified for the created account.

### Incident 2: Username mismatch

**Symptom:** The evaluator could not find `kirsty` on `stapp03`.

**Root cause:** The letter `r` was omitted from the username. Linux treats `kirsty` and `kisty` as distinct accounts. All subsequent checks repeated the original typo instead of comparing the result with the task requirements.

**Suggested remediation (execution not recorded):** If the original lab remains available, confirm that `kisty` exists and `kirsty` does not. For this newly created account, rename the login name:

```bash
id kisty
id kirsty
sudo usermod -l kirsty kisty
```

`usermod -l NEW_LOGIN OLD_LOGIN` changes the login name. It does not automatically rename the home directory or primary group. Inspect those separately if the requirements call for it.

For a fresh lab, confirm the newly assigned username and hostname first. If the requirements remain unchanged, the required account does not exist, and `/sbin/nologin` is executable, create it directly:

```bash
sudo useradd -s /sbin/nologin kirsty
```

Verify the exact required account and submit again:

```bash
id kirsty
getent passwd kirsty
sudo su - kirsty
```

Expected behavior: the account exists, its login shell points to `nologin`, and the login attempt is refused. These are expected results, not recorded terminal outputs of the corrected attempt.

**Status:** Root cause identified; subsequent platform validation passed (100%) as reported by the learner. The exact remediation procedure was not recorded.

## Engineering takeaways

- A terminal provides an interface for interacting with a shell; a shell such as Bash interprets commands. An interactive shell accepts commands from a user, while Bash can also execute scripts non-interactively.
- `nologin` is not a general-purpose shell. As an account's configured login program, it refuses normal login shell access. An authorized service manager can still execute processes under that account's identity without using its login shell.
- Service identities are useful for assigning file ownership and narrowly scoped permissions. Denying a login shell reduces unnecessary access but does not replace filesystem permissions, authentication policies, or other access controls.
- `sudo` grants authorized elevated privileges for a command. It should be used deliberately rather than as a universal fix for errors.
- `command -v nologin` returned `/usr/sbin/nologin`, while the configured path was `/sbin/nologin`. The latter worked in this lab. The relationship between these paths was not inspected; on some Linux systems they resolve to the same location through symbolic links.
- Technical verification must be paired with validation against the original requirements. Confirm exact resource names before changes and again before submitting.

For production administration, this exercise reinforces least privilege, target verification, controlled changes, and evidence-based troubleshooting. It does not establish production experience or demonstrate a functioning backup agent.

## References

- [KodeKloud 100 Days of DevOps](https://kodekloud.com/100-days-of-devops)

Local manual pages for further study (not consulted during the recorded execution): `man useradd`, `man usermod`, `man nologin`, `man passwd`, `man getent`, `man sudo`, and `man ssh`.
