# Day 004: Make a Bash Script Executable by All Users

**Date:** 2026-12-25  
**Domain:** Linux administration / file permissions  
**Status:** KodeKloud validation passed; see the target-server evidence note below.

## Objective

Grant all users the ability to execute the Bash script `/tmp/xfusioncorp.sh` directly. For this shell-script task, the file needs both read and execute permission for the owner, group, and others. Write permission is not required.

### Acceptance criteria

- The file `/tmp/xfusioncorp.sh` exists on the assigned application server.
- The owner, group, and other users have read and execute permission.
- The file does not need to be writable by everyone.
- KodeKloud accepts the result.

## Environment

| Component | Recorded value |
| --- | --- |
| Learning platform | KodeKloud Engineer |
| Organization | xFusionCorp Industries |
| Datacenter | Stratos |
| Script | `/tmp/xfusioncorp.sh` |
| File owner / group | `root:root` |
| Initial permission string | `----------` |
| Jump host user | `thor` |
| Initial target shown in the challenge brief | App Server 1 (`stapp01`) |
| Initial target account | `tony` |
| Target shown in the final passing screenshot | `stapp03` |
| Account shown in the final passing screenshot | `banner` |

> **Evidence note:** The challenge description and the first terminal transcript supplied during this lab identify App Server 1 (`stapp01`) and user `tony`. The final screenshot that displays the KodeKloud success message shows a session on `stapp03` as `banner`. I have kept the screenshot and hostnames exactly as recorded rather than relabeling `stapp03` as `stapp01`. Confirm the target shown in the active KodeKloud task before treating this screenshot as evidence for App Server 1.

## Concepts

### Linux permission categories

Linux permissions are assigned to three categories:

- **User (u):** the file owner.
- **Group (g):** users in the file's group.
- **Others (o):** everyone else.

The shorthand `a` means all three categories: user, group, and others.

### Permission types

- `r` means read: the file can be read.
- `w` means write: the file can be modified.
- `x` means execute: the file can be executed, subject to the operating system's other access controls.

For a shell script invoked directly, the interpreter needs to read the script contents as well as the file having execute permission. Therefore, execute permission alone (`x`) was not sufficient for this task.

## Implementation

### 1. Connect and identify the target

The initial terminal transcript shows the connection to App Server 1:

```bash
ssh tony@stapp01
whoami
hostname
```

Observed output:

```text
tony
stapp01
```

I checked the remote username and hostname before changing the file.

### 2. Inspect the script's initial permissions

```bash
ls -l /tmp/xfusioncorp.sh
```

Observed during the initial `stapp01` attempt:

```text
---------- 1 root root 40 Dec 25 10:50 /tmp/xfusioncorp.sh
```

The file was owned by `root`, belonged to the `root` group, and had no read, write, or execute bits set for the owner, group, or others.

The leading `-` in a long listing identifies a regular file. The following nine characters represent permissions for owner, group, and others.

### 3. First attempt: add execute permission only

I first ran the command without `sudo`:

```bash
chmod a+x /tmp/xfusioncorp.sh
```

Observed error:

```text
chmod: changing permissions of '/tmp/xfusioncorp.sh': Operation not permitted
```

The file was owned by `root`, while the command was running as the ordinary account (`tony` in the first transcript). A user who does not own a file generally cannot change its permission bits unless the command is run with appropriate administrative privileges.

I then ran:

```bash
sudo chmod a+x /tmp/xfusioncorp.sh
```

This command succeeded, but it added **execute permission only**. The resulting permission string was:

```text
---x--x--x
```

The numeric mode was `111` (execute for user, group, and others; no read or write permission).

KodeKloud rejected this first result with the following validation message:

```text
'/tmp/xfusioncorp.sh' (permissions 111) cannot be executed by tony, nobody on App Server 1: every user must be able to run it, and a shell script needs read permission as well as execute permission
```

This feedback identified the missing permission: the script also needed read access for all users.

### 4. Corrected attempt: add read and execute permission

The final passing screenshot records this session:

```bash
ssh banner@stapp03
whoami
hostname
ls -l /tmp/xfusioncorp.sh
```

Observed in the screenshot:

```text
banner
stapp03
---------- 1 root root 40 Dec 25 11:02 /tmp/xfusioncorp.sh
```

I attempted to change the permissions without `sudo`:

```bash
chmod a+rx /tmp/xfusioncorp.sh
```

Observed error in the screenshot:

```text
chmod: changing permissions of '/tmp/xfusioncorp.sh': Operation not permitted
```

I then used the authorized administrative privilege:

```bash
sudo chmod a+rx /tmp/xfusioncorp.sh
```

The command completed without an error. I checked the result:

```bash
ls -l /tmp/xfusioncorp.sh
```

Observed final output in the passing screenshot:

```text
-r-xr-xr-x 1 root root 40 Dec 25 11:02 /tmp/xfusioncorp.sh
```

### Important clarification about the permission error

The non-`sudo` command did **not** fail because `banner` was necessarily “not a sudoer.” It failed because the file was owned by `root`, and `chmod` was running with `banner`'s ordinary user privileges. The subsequent `sudo chmod a+rx` succeeded, which demonstrates that `banner` was authorized to use `sudo` for this operation.

If a user is not authorized to use `sudo`, `sudo` normally reports that the user is not permitted to run the requested command. That is different from the `Operation not permitted` error returned by the ordinary `chmod` command here.

## Permission verification

The final permission string was:

```text
-r-xr-xr-x
```

Breaking it down:

| Category | Permission string | Read | Write | Execute |
| --- | --- | :---: | :---: | :---: |
| Owner (`root`) | `r-x` | Yes | No | Yes |
| Group (`root`) | `r-x` | Yes | No | Yes |
| Others | `r-x` | Yes | No | Yes |

The numeric representation is `555`:

- Read (`r`) = 4
- Write (`w`) = 2
- Execute (`x`) = 1
- `r-x` = 4 + 1 = 5
- Owner, group, and others each have mode `5`, giving `555`.

The command used for the corrected permission change was:

```bash
sudo chmod a+rx /tmp/xfusioncorp.sh
```

| Component | Meaning |
| --- | --- |
| `sudo` | Run the command with authorized administrative privileges |
| `chmod` | Change file mode/permissions |
| `a` | All users: owner, group, and others |
| `+` | Add permissions without removing existing permissions |
| `r` | Read permission |
| `x` | Execute permission |
| `/tmp/xfusioncorp.sh` | Target script |

I did not grant write permission because the challenge only required users to execute the script. The script itself was not run as part of this permission change; the task was to set and verify its permissions.

## Platform validation

The final screenshot displays the KodeKloud message:

```text
CONGRATULATIONS!!!!
You have successfully completed the challenge. Results have been saved.
```

**Result:** KodeKloud displayed a successful completion message.

The screenshot also shows the corrected `a+rx` command, the initial permission error from running it without `sudo`, and the final `-r-xr-xr-x` permission string.

## Evidence

![Day 004 terminal permission correction and KodeKloud success result](screenshots/01-verification.png)

The screenshot has been cropped to the lab interface. The SSH host IP address, host-key fingerprint, and KodeKloud reference ID have been redacted. The terminal commands, final permissions, hostname, and success message remain visible. The screenshot visibly identifies `stapp03`; see the evidence note in the Environment section.

## Troubleshooting

### Issue 1: `Operation not permitted` when running `chmod` without `sudo`

**Symptom:**

```text
chmod: changing permissions of '/tmp/xfusioncorp.sh': Operation not permitted
```

**Cause:** The script was owned by `root`, and the command was executed as the regular account (`tony` in the first attempt and `banner` in the passing screenshot). That account could not change the root-owned file's permission bits directly.

**Resolution:** Use `sudo` where authorized:

```bash
sudo chmod a+rx /tmp/xfusioncorp.sh
```

### Issue 2: Execute-only permissions failed validation

**Symptom:** The first attempt used:

```bash
sudo chmod a+x /tmp/xfusioncorp.sh
```

This produced permission mode `111`, but KodeKloud reported that a shell script also needs read permission to be run directly by every user.

**Resolution:** Add both read and execute permission for all categories:

```bash
sudo chmod a+rx /tmp/xfusioncorp.sh
```

**Final permission mode:** `555` (`-r-xr-xr-x`).

## Engineering takeaways

- **Inspect before changing:** `ls -l` reveals the file's owner, group, and permission bits.
- **Ownership matters:** A regular user generally cannot change permissions on a file owned by another user. Use `sudo` only when authorized and necessary.
- **Execute-only was insufficient:** The initial `a+x` change produced mode `111`; the validator explained that direct execution of this shell script also required read permission.
- **Least privilege:** `a+rx` grants read and execute to all three permission categories without granting write access.
- **Symbolic permissions:** `a+rx` means add read and execute for user, group, and others.
- **Numeric permissions:** `555` represents read and execute (`4 + 1`) for each category.
- **Evidence accuracy:** The initial challenge brief named `stapp01`, but the final passing screenshot shows `stapp03`. Host identity should be checked against the active task before publishing evidence as proof for a particular server.

## References

- [KodeKloud 100 Days of DevOps](https://kodekloud.com/100-days-of-devops)
- [chmod(1) — Linux manual](https://man7.org/linux/man-pages/man1/chmod.1.html)
- [GNU Coreutils: File permissions](https://www.gnu.org/software/coreutils/manual/html_node/File-permissions.html)

*Documentation based on the terminal transcript, evaluator feedback, and screenshot supplied for this lab, with AI-assisted explanations and editing.*
