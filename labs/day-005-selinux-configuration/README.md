# Day 005: Install and Configure SELinux

**Date:** 2026-12-26  
**Domain:** Linux administration / system security  
**Status:** KodeKloud validation passed (no manual reboot performed).

## Objective

Install the required SELinux packages on the assigned application server and configure SELinux to remain disabled for the time being. The security team plans to re-enable it after completing the necessary policy configuration. A scheduled maintenance reboot is already planned, so I must not reboot the server myself.

### Acceptance criteria

- Required SELinux packages are installed.
- The persistent configuration specifies `SELINUX=disabled`.
- No manual reboot is performed; the current runtime status is not the acceptance criterion.
- The KodeKloud validator accepts the implementation.

## Environment

| Component | Recorded value |
| --- | --- |
| Platform | KodeKloud Engineer / 100 Days of DevOps |
| Organization | xFusionCorp Industries |
| Datacenter | Stratos |
| Initial challenge brief | App Server 3 (`stapp03`) |
| Server in terminal transcript and passing screenshot | App Server 1 (`stapp01`) |
| Remote account | `tony` |
| Jump host account | `thor` |
| Operating system | CentOS Stream 9 |
| Package manager | DNF / RPM |
| Virtualization | `container-other` |
| Configuration | `/etc/selinux/config` |

> **Evidence note:** The original brief named `stapp03`, but all recorded implementation commands and the passing screenshot show `stapp01`. The platform accepted the displayed task instance. I cannot independently establish why the target differed, so this write-up does not claim that App Server 3 was modified. I should always compare the hostname with the active challenge before making changes.

## Concepts

SELinux (Security-Enhanced Linux) adds mandatory access control (MAC) to Linux. Traditional discretionary access control (DAC) uses ownership and permissions such as read, write, and execute. SELinux adds policy-based restrictions using security contexts (labels) on processes and resources.

| State | Behavior |
| --- | --- |
| Enforcing | Enforces the loaded policy and denies prohibited access. |
| Permissive | Allows operations that would violate the policy and logs relevant violations. |
| Disabled | No SELinux policy is loaded or enforced; complete kernel-level disabling on Enterprise Linux 9 requires a boot parameter. |

Persistent settings describe how SELinux should initialize, while runtime status describes its current operation. These are not interchangeable.

## Implementation

### 1. Connect and identify the environment

```bash
whoami
hostname
ssh tony@stapp01
whoami
hostname
cat /etc/os-release
```

Observed remote identity and selected OS information:

```text
tony
stapp01
NAME="CentOS Stream"
VERSION="9"
ID="centos"
ID_LIKE="rhel fedora"
PLATFORM_ID="platform:el9"
PRETTY_NAME="CentOS Stream 9"
```

`whoami` identifies the current account; `hostname` identifies the server. `/etc/os-release` identifies the distribution and version, which helps determine the package manager and distribution-specific SELinux behavior.

### 2. Inspect existing packages

```bash
rpm -qa | grep -in selinux
```

Observed output:

```text
81:libselinux-3.6-1.el9.x86_64
170:libselinux-utils-3.6-1.el9.x86_64
```

`rpm -qa` queries all installed RPM packages. The pipe (`|`) passes the output to `grep`. The `-i` option ignores case and `-n` displays line numbers, not package IDs.

The filter does not find all SELinux-related tools because some package names, such as `policycoreutils`, do not contain the word `selinux`. I therefore queried the relevant packages directly:

```bash
rpm -q selinux-policy selinux-policy-targeted policycoreutils
```

Observed output before installation:

```text
package selinux-policy is not installed
package selinux-policy-targeted is not installed
policycoreutils-3.6-2.1.el9.x86_64
```

| Package | Purpose | Initial state |
| --- | --- | --- |
| `libselinux` | SELinux user-space library | Installed |
| `libselinux-utils` | Basic SELinux utilities | Installed |
| `policycoreutils` | Core SELinux policy administration tools | Installed |
| `selinux-policy` | Base SELinux policy infrastructure | Missing |
| `selinux-policy-targeted` | Targeted security policy | Missing |

### 3. Install missing packages

The guided installation command was:

```bash
sudo dnf install selinux-policy selinux-policy-targeted
```

`sudo` provides authorized administrative privileges. `dnf install` resolves dependencies and installs the requested packages from configured repositories. The installation transaction itself was not retained in my terminal transcript; the subsequent RPM query verifies the result.

```bash
rpm -q selinux-policy selinux-policy-targeted policycoreutils
```

Observed output after installation:

```text
selinux-policy-38.1.89-1.el9.noarch
selinux-policy-targeted-38.1.89-1.el9.noarch
policycoreutils-3.6-9.el9.x86_64
```

The two missing policy packages were now installed. The `policycoreutils` release also changed from `3.6-2.1.el9` to `3.6-9.el9`. The exact DNF transaction details are not available.

### 4. Inspect and back up the configuration

```bash
cat /etc/selinux/config
```

The initial active settings were:

```ini
SELINUX=enforcing
SELINUXTYPE=targeted
```

I initially copied the SSH configuration from the previous lab by mistake (see Troubleshooting). I then corrected the paths:

```bash
sudo cp -a /etc/selinux/config /etc/selinux/config.bak
sudo ls -l /etc/selinux/config /etc/selinux/config.bak
sudo diff /etc/selinux/config /etc/selinux/config.bak
```

Observed file listing:

```text
-rw-r--r-- 1 root root 1175 Dec 26 21:18 /etc/selinux/config
-rw-r--r-- 1 root root 1175 Dec 26 21:18 /etc/selinux/config.bak
```

The `-a` option preserves attributes when copying. Both files had matching ownership, permissions, size and timestamp. `diff` returned no output, indicating that their contents matched.

### 5. Modify the persistent setting

```bash
sudo vi /etc/selinux/config
```

The guided `vi` workflow was to search for `/^SELINUX=`, replace the active line with `cc`, type `SELINUX=disabled`, then press Esc and enter `:wq` to save and exit. The terminal transcript confirms the editor was opened and the resulting file was changed; individual keystrokes were not recorded.

Final active settings:

```ini
SELINUX=disabled
SELINUXTYPE=targeted
```

The policy type was preserved because it was outside the scope of the requested change.

### 6. Inspect the boot environment

CentOS Stream 9 follows the Enterprise Linux 9 distinction described in the configuration file: `SELINUX=disabled` prevents policy loading, while the `selinux=0` kernel argument is needed to disable SELinux completely at the kernel level on a bootable system.

Before considering bootloader changes, I inspected the environment:

```bash
systemd-detect-virt
rpm -q grubby
```

Observed output:

```text
container-other
package grubby is not installed
```

The lab environment was identified as a container. Containers typically share the host kernel and do not independently manage its boot parameters. I did not install `grubby`, change kernel arguments, or reboot. The lab validator accepted the persistent file configuration.

## Verification

### Verify the installed packages

```bash
rpm -q selinux-policy selinux-policy-targeted policycoreutils
```

Final observed output:

```text
selinux-policy-38.1.89-1.el9.noarch
selinux-policy-targeted-38.1.89-1.el9.noarch
policycoreutils-3.6-9.el9.x86_64
```

### Verify the active setting

```bash
grep -n '^SELINUX=' /etc/selinux/config
```

Observed output:

```text
22:SELINUX=disabled
```

The `^` anchors the search to the start of the line, avoiding commented examples. `-n` reports the matching line number.

### Verify that only the intended line changed

```bash
sudo diff /etc/selinux/config.bak /etc/selinux/config
```

Observed output:

```diff
22c22
< SELINUX=enforcing
---
> SELINUX=disabled
```

`22c22` means line 22 changed. The `<` line is the original value from the backup, while the `>` line is the new value. No other content differences were reported.

### Platform validation

KodeKloud displayed a successful completion message and confirmed that the results were saved. The actual post-reboot kernel state was not observed. The verified result is the installed packages, persistent configuration, and successful lab evaluation without a manual reboot.

## Evidence

![Day 005 KodeKloud success and terminal verification of SELinux configuration and packages](screenshots/01-verification.png)

The screenshot is cropped to the lab interface and the task reference identifier is obscured. The successful completion message, commands, package versions, hostname, and final configuration remain visible.

## Troubleshooting

### Issue 1: Required policy packages were absent

**Symptom:** `rpm -q` reported that `selinux-policy` and `selinux-policy-targeted` were not installed.

**Resolution:** Install the missing packages using DNF and verify their presence with `rpm -q`. The post-installation query confirmed both packages were present.

### Issue 2: Backed up the wrong configuration file

I reused a command from the SSH root-login hardening lab without replacing its paths:

```bash
sudo cp -a /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
sudo ls -l /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
```

Observed output:

```text
-rw------- 1 root root 3687 Jul 10 2024 /etc/ssh/sshd_config
-rw------- 1 root root 3687 Jul 10 2024 /etc/ssh/sshd_config.bak
```

**Diagnosis:** The command executed successfully but copied the wrong file. It did not back up SELinux. The active SSH configuration was not edited, although the command could have overwritten a preexisting SSH backup.

**Correction:** Use the actual SELinux configuration path, verify the copy, and compare its contents before editing.

```bash
sudo cp -a /etc/selinux/config /etc/selinux/config.bak
sudo diff /etc/selinux/config /etc/selinux/config.bak
```

**Lesson:** A successful command is not necessarily a successful task. Verify both the source and destination paths before making changes.

### Issue 3: Bootloader management was not appropriate for the environment

**Observation:** `systemd-detect-virt` reported `container-other` and `rpm -q grubby` reported that the package was not installed.

**Decision:** Avoid bootloader changes because this lab is containerized. This was an environment limitation, not a failed installation or a bootloader error. In a real Enterprise Linux 9 server with independent boot management, complete kernel-level disabling would require a separate authorized boot configuration change and a reboot.

## Engineering takeaways

- Identify the operating system and confirm the target hostname before making changes.
- Use RPM queries to inspect installed software and DNF to resolve package dependencies and install missing components.
- Installing policy packages and enabling SELinux enforcement are separate operations.
- Back up the correct configuration before editing; use `diff` to check the backup and the intended change.
- Distinguish persistent configuration, runtime status, and actual post-reboot behavior.
- Inspect virtualization and boot capabilities rather than applying physical-server procedures indiscriminately to containers.
- Do not disable SELinux casually in production. Prefer enforcing mode for normal operation and consider permissive mode for authorized policy troubleshooting. Disabling it here was a specific lab requirement. Re-enabling on a real system may require policy configuration, filesystem relabeling, and a planned reboot.

## References

- [KodeKloud 100 Days of DevOps](https://kodekloud.com/100-days-of-devops)
- [Red Hat Enterprise Linux 9: Using SELinux](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/using_selinux/index) (official documentation referenced in the lab configuration file).
- Local documentation: `/etc/selinux/config`, including the Enterprise Linux 9 boot-parameter note.

*Documentation based on my recorded lab commands, guided implementation, observed terminal output, and KodeKloud success screenshot, with AI-assisted explanations and editing.*
