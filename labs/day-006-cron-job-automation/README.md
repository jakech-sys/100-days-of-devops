# Day 006: Linux Cron Job Automation

**Date:** 2026-12-27  
**Domain:** Linux administration / task scheduling / automation  
**Status:** Passed - all three application servers verified and KodeKloud validation successful.

## Objective

The Nautilus system administration team wanted to test scheduled automation before deploying its operational scripts in the Stratos Datacenter. My task was to install `cronie`, start `crond`, and configure the following job in the root user's crontab on all three application servers:

```cron
*/5 * * * * echo hello > /tmp/cron_text
```

The job must run at every five-minute clock boundary and write `hello` to `/tmp/cron_text`.

## Environment

| Server | Hostname | Account |
| --- | --- | --- |
| Jump host | `jump-host` | `thor` |
| App Server 1 | `stapp01` | `tony` |
| App Server 2 | `stapp02` | `steve` |
| App Server 3 | `stapp03` | `banner` |

I confirmed CentOS Stream 9 on App Server 1 using `/etc/os-release`. All three servers reported the same Enterprise Linux 9 build of `cronie` during final verification. I used SSH for remote administration, RPM for package queries, DNF for package installation guidance, systemd for service management, and crontab for scheduling.

## Technical concepts

| Component | Purpose |
| --- | --- |
| `cron` | Time-based job scheduling mechanism |
| `cronie` | Software package providing cron functionality |
| `crond` | Background daemon that runs scheduled jobs |
| `crontab` | Utility for viewing or editing a user's schedule |
| Root crontab | User-specific schedule whose jobs run as root |

A user crontab entry has five time fields followed by a command. Unlike entries in `/etc/crontab`, a user crontab entry does not include a separate username field.

| Field | Value | Meaning |
| --- | --- | --- |
| Minute | `*/5` | Minutes 00, 05, 10, ..., 55 |
| Hour | `*` | Every hour |
| Day of month | `*` | Every day of the month |
| Month | `*` | Every month |
| Day of week | `*` | Every day of the week |
| Command | `echo hello > /tmp/cron_text` | Write `hello` and a newline to the file |

The `>` shell redirection creates or truncates the destination file; `>>` would append instead. The job runs on clock boundaries, not five minutes after the crontab is saved.

## Implementation

### 1. Connect to App Server 1 and identify the environment

From the jump host, I ran:

```bash
whoami
hostname
ssh tony@stapp01
hostname
whoami
cat /etc/os-release
```

The jump host returned `thor` and `jump-host`. On the target, I verified `stapp01`, `tony`, and the following OS information:

```text
NAME="CentOS Stream"
VERSION="9"
ID="centos"
PLATFORM_ID="platform:el9"
PRETTY_NAME="CentOS Stream 9"
```

Verifying the hostname and OS before administrative changes helps prevent configuration mistakes and determines which package manager to use.

### 2. Check and install cronie

```bash
rpm -q cronie
```

Initial output on App Server 1:

```text
package cronie is not installed
```

The guided installation command was:

```bash
sudo dnf install cronie
```

DNF resolves package dependencies and installs software from configured repositories. The installation transaction was not retained in the supplied terminal evidence, but the subsequent package query confirmed installation:

```bash
rpm -q cronie
```

```text
cronie-1.5.7-16.el9.x86_64
```

### 3. Start and verify the cron service

```bash
sudo systemctl start crond
systemctl is-active crond
```

Observed output:

```text
active
```

`systemctl start` starts the service now. It does not by itself configure the service to start automatically after reboot. The challenge required the running service, not explicit boot-time enablement; enablement was not verified.

### 4. Configure root's crontab

I inspected root's existing schedule:

```bash
sudo crontab -l
```

```text
no crontab for root
```

This indicates there was no existing root crontab. I then opened the editor:

```bash
sudo crontab -e
```

I added the required entry and saved it:

```cron
*/5 * * * * echo hello > /tmp/cron_text
```

Observed editor messages:

```text
no crontab for root - using an empty one
crontab: installing new crontab
```

I verified the saved schedule:

```bash
sudo crontab -l
```

```text
*/5 * * * * echo hello > /tmp/cron_text
```

Using `sudo crontab -e` edits root's schedule instead of my ordinary user's schedule (under the lab's sudo configuration). `-e` edits and `-l` lists. Existing entries should be preserved when editing a crontab.

### 5. Verify job execution

```bash
date
sudo cat /tmp/cron_text
```

The server reported `Sun Dec 27 10:12:53 UTC 2026`. The first file check failed because the file did not yet exist. I checked again later and obtained:

```text
hello
```

This is evidence consistent with the job executing, in addition to the verified schedule and running daemon. See [App Server 1 evidence](screenshots/01-app-server-1.png).

### 6. Repeat on App Servers 2 and 3

I applied the same workflow on the other two servers, returning to the jump host between sessions.

```bash
exit
ssh steve@stapp02
# Repeat package, service, crontab and execution checks.
exit
ssh banner@stapp03
# Repeat package, service, crontab and execution checks.
```

The individual installation transactions were not captured. The final centralized verification below confirms the installed package, service state, root schedule, and output file on every server. App Server 2's terminal evidence also records troubleshooting during configuration.

## Troubleshooting

### Issue 1: Incorrect service name on App Server 2

Command entered:

```bash
systemctl start -l crontab
```

Observed error:

```text
Failed to start crontab.service: Unit crontab.service not found.
```

The package provides the daemon `crond`; `crontab` is the schedule management utility, not the service. The `-l` option was unnecessary for starting a service. I then tried `systemctl start crond`, which prompted for authorization, followed by the explicit privileged command:

```bash
sudo systemctl start crond
systemctl is-active crond
```

Observed result: `active`.

**Lesson:** Distinguish software packages, services, and command-line utilities before invoking them.

### Issue 2: Misspelled command on App Server 2

```bash
sudo crontabl -l
```

Observed error:

```text
sudo: crontabl: command not found
```

I corrected the extra `l` in the command:

```bash
sudo crontab -l
```

The corrected command returned `no crontab for root`. I then created and verified the schedule.

**Lesson:** Check the spelling of a command before assuming a package or service is broken.

### Issue 3: Output file missing before the first observed execution

On App Servers 1 and 2, the initial check returned:

```text
cat: /tmp/cron_text: No such file or directory
```

The schedule was configured, but the file had not yet been created when I checked. I retried after allowing a scheduled execution opportunity. Both servers eventually returned `hello`. The observed behavior was consistent with a scheduling timing issue rather than a failed configuration; the exact first execution timestamps were not recorded.

**Lesson:** A configured cron job is not an immediately executed command. Verify the server's clock and allow the scheduled boundary to occur. If the output is still missing, inspect service logs, permissions, and the crontab.

![App Server 2 troubleshooting and recovery](screenshots/02-app-server-2-troubleshooting.png)

### Issue 4: Sudo authentication retry during centralized verification

During verification on `stapp01`, sudo returned `Sorry, try again.` I retried authentication successfully and the loop continued. No password is recorded in the documentation.

**Lesson:** Distinguish authentication failures from command or service failures. Never expose credentials in GitHub documentation.

## Centralized multi-server verification

Instead of repeatedly opening interactive sessions, I used a Bash loop from the jump host to check all three servers in one invocation:

```bash
for server in tony@stapp01 steve@stapp02 banner@stapp03
do
    echo "===== Checking $server ====="
    ssh -t "$server" 'hostname; rpm -q cronie; systemctl is-active crond; sudo crontab -l; cat /tmp/cron_text'
done
```

| Element | Purpose |
| --- | --- |
| `for server in ...` | Iterate over the three SSH destinations |
| `"$server"` | Expand the current destination while preserving it as one argument |
| `ssh -t` | Allocate a pseudo-terminal for interactive sudo authentication |
| Single-quoted command string | Send the commands to the remote shell |
| `;` | Separate remote commands; later commands still run if an earlier one fails |
| `done` | End the loop |

This is sequential remote administration, not parallel execution. Password prompts still require interaction. The loop is a useful manual verification aid, not a strict automated pass/fail test: it does not aggregate individual command exit statuses.

### Actual final results

| Check | stapp01 | stapp02 | stapp03 |
| --- | --- | --- | --- |
| Hostname | stapp01 | stapp02 | stapp03 |
| `cronie` installed | Yes | Yes | Yes |
| `crond` state | active | active | active |
| Exact root cron entry present | Yes | Yes | Yes |
| `/tmp/cron_text` contents | hello | hello | hello |

All three returned `cronie-1.5.7-16.el9.x86_64` and the exact required cron entry. The output file was readable and contained `hello` on each server. The loop did not test simultaneous execution or measure clock synchronization.

![Centralized SSH verification of all three servers](screenshots/03-centralized-verification.png)

## Final validation

KodeKloud displayed a successful challenge completion message. All requested configuration and execution checks passed in the recorded lab evidence.

![KodeKloud successful challenge completion](screenshots/04-challenge-completion.png)

## Engineering takeaways

- Inspect the target environment before installing software or changing configuration.
- Installing a package, running its service, and configuring jobs are separate operations.
- Use the correct user's crontab and verify the saved entry.
- Check scheduled execution independently of configuration.
- Reduce repetitive work with Bash loops and remote SSH commands.
- In production, use least-privilege service accounts where possible, avoid predictable temporary-file paths for privileged jobs, manage secrets securely, and monitor scheduled job failures. The root-owned job writing to `/tmp` was required by this lab; it is not a general production design recommendation.

## Evidence files

| Screenshot | Evidence |
| --- | --- |
| [01-app-server-1.png](screenshots/01-app-server-1.png) | Service, root schedule, missing-file check and successful output |
| [02-app-server-2-troubleshooting.png](screenshots/02-app-server-2-troubleshooting.png) | Incorrect service, command typo, correction and output |
| [03-centralized-verification.png](screenshots/03-centralized-verification.png) | All three servers checked from the jump host |
| [04-challenge-completion.png](screenshots/04-challenge-completion.png) | Successful KodeKloud evaluation and final terminal evidence |

Four screenshots were selected from six submitted images. The individual App Server 3 screenshots were omitted because the centralized verification already records its results. The completion image was cropped to remove unrelated browser/desktop UI and the task reference ID was obscured; terminal evidence was retained.

## Further reading

On a Linux server with the relevant manual pages installed:

```bash
man 5 crontab
man 1 crontab
man 8 crond
man systemctl
man ssh
```
