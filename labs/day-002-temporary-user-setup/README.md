# Day 002: Temporary Linux User Account with an Expiration Date

**Date:** 2026-12-16  
**Domain:** Linux administration / identity and access management  
**Status:** Verified — passed KodeKloud validation

## Objective

Provision a temporary Linux account for a developer assigned to the Nautilus project. Configure account expiration so that normal new login access is denied after the account reaches its expiration date.

### Acceptance criteria

- The account `ravi` exists on App Server 1 (`stapp01`).
- The username is entirely lowercase.
- The account expiration date is `2027-04-15`.
- The configuration is verified locally and passes automated lab validation.

## Environment

| Component | Value |
| --- | --- |
| Learning platform | KodeKloud Engineer |
| Project | Nautilus |
| Datacenter | Stratos |
| Operating system | Linux (distribution and version not inspected) |
| Jump host / user | `jump-host` / `thor` |
| Target server / administrator | `stapp01` / `tony` |
| Temporary user | `ravi` |
| Required expiration | `2027-04-15` |
| Tools | SSH, `sudo`, `useradd`, `id`, `getent`, `chage` |

## Implementation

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

I identified my current user and host before connecting to the application server.

### 2. Inspect the user database on the jump host

```bash
id ravi
getent passwd ravi
```

Observed output:

```text
id: ‘ravi’: no such user
```

`getent passwd ravi` returned no output. These checks were performed on the jump host, so they did not establish whether `ravi` existed on the target server. The correct approach is to repeat them on `stapp01` before creating the account.

### 3. Connect to the target server

```bash
ssh tony@stapp01
```

SSH displayed a first-connection host authenticity prompt. I accepted the presented host key and authenticated as `tony`. The SSH client recorded the host key in its known hosts database. In production, the fingerprint should be verified through a trusted source before acceptance.

I then confirmed the remote identity and hostname:

```bash
whoami
hostname
```

Observed output:

```text
tony
stapp01
```

### 4. Create the temporary user

```bash
sudo useradd -e 2027-04-15 ravi
```

| Component | Purpose |
| --- | --- |
| `sudo` | Run the command with authorized administrative privileges |
| `useradd` | Create a local Linux user account |
| `-e` | Specify the account expiration date (`--expiredate`) |
| `2027-04-15` | Required expiration date in `YYYY-MM-DD` format |
| `ravi` | Required lowercase username |

The command completed without a reported error. No password, extra group membership, or custom login shell was explicitly configured because these were outside the lab requirements.

I ran `whoami` again and received `tony`, confirming that `sudo` had elevated privileges for the command without permanently changing my shell identity.

## Verification

### 1. Confirm user existence

```bash
id ravi
```

Observed output:

```text
uid=1001(ravi) gid=1001(ravi) groups=1001(ravi)
```

The system recognized `ravi` with UID `1001` and primary GID `1001`.

### 2. Inspect account configuration

```bash
getent passwd ravi
```

Observed output:

```text
ravi:x:1001:1001::/home/ravi:/bin/bash
```

This confirmed the username, numerical identity, configured home directory path, and default Bash login shell. It does not prove the home directory exists or that authentication credentials are usable.

### 3. Confirm account expiration

```bash
sudo chage -l ravi
```

Observed output:

```text
Last password change                                    : Dec 16, 2026
Password expires                                        : never
Password inactive                                       : never
Account expires                                         : Apr 15, 2027
Minimum number of days between password change          : 0
Maximum number of days between password change          : 99999
Number of days of warning before password expires       : 7
```

The `Account expires` field confirmed the required date. Password expiration is a separate policy; its value of `never` does not override account expiration.

### 4. Automated validation

| Acceptance criterion | Result |
| --- | --- |
| Correct target server (`stapp01`) | Passed |
| Account `ravi` exists | Passed |
| Lowercase username | Passed |
| Expiration date (`2027-04-15`) | Passed |
| KodeKloud automated validation | Passed |

The platform displayed: "You have successfully completed the challenge." All required configuration was verified. Actual login behavior at the future expiration date was not tested.

## Evidence

The screenshot captures the actual terminal implementation, the verified account expiration date, and the successful KodeKloud evaluation.

![Day 002 - Temporary user account creation and successful validation](screenshots/01-verification.png)

The internal IP address, SSH host key fingerprint, and lab reference ID have been redacted before publication. Commands and verification results remain unchanged.

## Troubleshooting

No command execution errors requiring remediation or failed platform validation occurred during this lab. However, the initial existence checks were performed on the jump host instead of App Server 1. In future labs, I will verify the remote hostname and inspect the target system before making changes.

The SSH authenticity prompt and the initial `sudo` security lecture were informational security mechanisms, not failures.

## Engineering takeaways

- **Identity lifecycle management:** Temporary accounts reduce the risk of unnecessary access persisting beyond an assignment. Expiration is one component of offboarding, not a complete solution.
- **Account vs. password expiration:** Account expiration limits the account's validity; password expiration controls password aging. These are independent settings.
- **Linux account databases:** `/etc/passwd` holds general account information. The eighth field of `/etc/shadow` stores local account expiration as days since the Unix epoch. `chage -l` presents this information in human-readable form. Full shadow records should not be published.
- **Expiration limitations:** Reaching the expiration date does not automatically delete files, terminate existing sessions or processes, or revoke access to other systems. Enforcement depends on the login mechanism and account policies.
- **Remote administration:** Commands inspect the system on which they run. A jump host's user database is not evidence of the target server's local account state.
- **SSH host authentication:** Verify unfamiliar server fingerprints through a trusted channel before accepting them in production.
- **Verification and validation:** Use independent checks (`id`, `getent`, and `chage`) and compare their results with the exact requirements before submitting a lab.

## References

- [KodeKloud 100 Days of DevOps](https://kodekloud.com/100-days-of-devops)
- [useradd(8) — Linux manual](https://man7.org/linux/man-pages/man8/useradd.8.html)
- [chage(1) — Linux manual](https://man7.org/linux/man-pages/man1/chage.1.html)
- [shadow(5) — Linux manual](https://man7.org/linux/man-pages/man5/shadow.5.html)

*Documentation based on my actual lab execution and platform result, with AI-assisted explanations and editing.*
