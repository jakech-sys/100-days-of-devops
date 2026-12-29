# Day 008: Install Ansible on the Jump Host

**Date:** 2026-12-29  
**Domain:** Configuration management / Python package management / Linux administration  
**Status:** Passed — KodeKloud confirmed successful completion after the lab reset.

## Objective

Prepare the Nautilus jump host as an Ansible control node so that the DevOps team can later automate tasks on application servers in the Stratos Datacenter.

The challenge required installing Ansible using `pip3` only, pinning the requested package version, and making the `ansible` executable available to all users through their default `PATH`.

The original task specified Ansible **4.10.0**. After resetting the lab, the required version changed to **4.7.0**. I completed the refreshed task with 4.7.0. The troubleshooting steps below include observations from the original instance, followed by the final verification from the refreshed instance.

## Environment

| Component | Observed value |
| --- | --- |
| Control node | `jump-host` |
| Administrative account | `thor` (with sudo access) |
| Operating system | CentOS Stream 9 |
| Python | 3.9.19 |
| pip | 21.3.1 |
| Final Ansible community package | 4.7.0 |
| Ansible Core | 2.11.12 |
| Python package directory | `/usr/local/lib/python3.9/site-packages` |
| Installed executable | `/usr/local/bin/ansible` |

## Technical concepts

- **Ansible controller:** The machine from which Ansible commands and playbooks are executed. Ansible can manage Linux servers remotely over SSH without a dedicated Ansible agent on each managed node.
- **pip3:** A Python package manager that installs Python packages and resolves their dependencies.
- **Version pinning:** The `==` operator specifies an exact package version instead of allowing pip to select a newer release.
- **PATH:** A colon-separated list of directories used by the shell to locate commands. Different users may have different default search paths.
- **Symbolic link:** A filesystem entry that points to another file or directory, allowing access through an alternative path without duplicating the original file.
- **Ansible vs. Ansible Core:** The community package includes the core automation engine and collections. `pip3 show ansible` reports the community package version, whereas `ansible --version` reports the core engine version.

## Implementation

### 1. Inspect the controller environment

I first verified that I was operating on the jump host as the correct user.

```bash
whoami
hostname
cat /etc/os-release
python --version
python3 --version
pip3 --version
```

Relevant observed output from the original instance:

```text
thor
jump-host
PRETTY_NAME="CentOS Stream 9"
bash: python: command not found
Python 3.9.19
pip 21.3.1 from /usr/lib/python3.9/site-packages/pip (python 3.9)
```

The `python` command was unavailable, but `python3` was installed and working. No Python installation or alias change was necessary.

### 2. Check for an existing Ansible installation

```bash
pip3 show ansible
command -v ansible
```

Observed output:

```text
WARNING: Package(s) not found: ansible
```

`command -v ansible` returned no output. This indicated that Ansible was not installed in the inspected Python environment and that its executable was not discoverable in the current PATH.

### 3. Install the required Ansible version

For the original lab instance, I installed Ansible 4.10.0 and verified it with `pip3 show ansible`. The installation command used in the walkthrough was:

```bash
sudo pip3 install ansible==4.10.0
```

After resetting the lab, the required version was 4.7.0. The final screenshot records the following installation command:

```bash
sudo pip3 install ansible==4.7.0
```

`sudo` provided the privileges needed for a system-wide installation. `pip3` installed the requested Ansible package and resolved its dependencies, including `ansible-core`, Jinja2, PyYAML and cryptography.

Ansible itself was installed using pip3, not an operating-system package manager.

### 4. Verify the package and executable

```bash
pip3 show ansible
ansible --version
command -v ansible
echo "$PATH"
```

The original instance returned the following selected values:

```text
Name: ansible
Version: 4.10.0
Location: /usr/local/lib/python3.9/site-packages
Requires: ansible-core
```

```text
ansible [core 2.11.12]
executable location = /usr/local/bin/ansible
```

```text
/usr/local/bin/ansible
/home/thor/.local/bin:/home/thor/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
```

The package and executable were present, and Thor could run Ansible by name because `/usr/local/bin` was in Thor's PATH.

## Troubleshooting

The following diagnostic work was performed in the original 4.10.0 lab instance. The final 4.7.0 instance is verified separately below.

### Issue 1: The `python` command was not found

```text
bash: python: command not found
```

**Cause:** The unversioned `python` command was not available in the current environment.

**Resolution:** Used `python3 --version` and `pip3 --version` to verify the installed Python 3 environment. No unnecessary installation was performed.

### Issue 2: Root could not find Ansible

To verify that the system-wide installation was accessible to another user, I started a root login shell:

```bash
sudo -i
whoami
command -v ansible
ansible --version
```

Observed result:

```text
root
bash: ansible: command not found
```

`command -v ansible` returned no output. Instead of reinstalling Ansible, I investigated its permissions, absolute path and root's PATH.

```bash
ls -l /usr/local/bin/ansible
/usr/local/bin/ansible --version
echo "$PATH"
```

Observed results:

```text
-rwxr-xr-x 1 root root 6437 Dec 29 16:13 /usr/local/bin/ansible
```

```text
ansible [core 2.11.12]
```

```text
/root/.local/bin:/root/bin:/usr/local/sbin:/sbin:/bin:/usr/sbin:/usr/bin
```

**Root cause:** The executable was installed correctly with mode `755`, and root could execute it directly. However, `/usr/local/bin` was missing from root's PATH.

**Resolution:** I checked that the destination was unused before creating a symbolic link in `/usr/bin`, a directory present in both users' PATH variables.

```bash
ls -ld /usr/bin/ansible
```

```text
ls: cannot access '/usr/bin/ansible': No such file or directory
```

```bash
ln -s /usr/local/bin/ansible /usr/bin/ansible
command -v ansible
ansible --version
```

Observed result:

```text
/bin/ansible
ansible [core 2.11.12]
```

No file permissions were weakened, and no second copy of Ansible was installed.

### Issue 3: The executable appeared under `/bin` instead of `/usr/bin`

I expected the new command path to be `/usr/bin/ansible`, but Bash returned `/bin/ansible`. I verified the filesystem layout rather than assuming that the link was incorrect.

```bash
ls -ld /bin
ls -l /usr/bin/ansible
readlink -f /bin/ansible
```

Observed results (timestamps and sizes omitted):

```text
/bin -> usr/bin
/usr/bin/ansible -> /usr/local/bin/ansible
/usr/local/bin/ansible
```

CentOS Stream 9 uses a merged `/usr` layout in this environment, where `/bin` points to `/usr/bin`. Root's PATH searches `/bin` before `/usr/bin`, so the shell finds `/bin/ansible` first.

```mermaid
flowchart LR
    A[Root runs ansible] --> B["/bin/ansible"]
    B --> C["/usr/bin/ansible"]
    C --> D["/usr/local/bin/ansible"]
    E[Thor runs ansible] --> D
```

### Issue 4: Ansible initialization failed for the restricted `nobody` account

I performed an additional test as an unprivileged system account to investigate global executable accessibility:

```bash
su -s /bin/bash nobody -c 'whoami; command -v ansible; ansible --version'
```

Selected observed output:

```text
nobody
/bin/ansible
PermissionError: [Errno 13] Permission denied: b'/.ansible'
```

Ansible was discoverable and could be launched, but it failed to initialize its local temporary directory. I checked the account and its HOME variable:

```bash
getent passwd nobody
su -s /bin/bash nobody -c 'echo "$HOME"'
```

```text
nobody:x:65534:65534:Kernel Overflow User:/:/sbin/nologin
/
```

**Root cause:** The `nobody` account has `/` as its home directory and a non-login shell. It cannot write `/.ansible/tmp`. This is a runtime environment issue, not an executable permission or PATH issue.

**Resolution for the diagnostic test:** I temporarily ran a shell as `nobody`, created a private temporary directory and supplied it to Ansible for that command only.

```bash
su -s /bin/bash nobody
whoami
cd /tmp
tmpdir=$(mktemp -d)
echo "$tmpdir"
ls -ld "$tmpdir"
ANSIBLE_LOCAL_TEMP="$tmpdir" ansible --version
rmdir "$tmpdir"
exit
```

The temporary directory was owned by `nobody` with mode `700`. The version command returned:

```text
[WARNING]: Failed to create the directory '/.ansible': [Errno 13] Permission denied: b'/.ansible'
ansible [core 2.11.12]
```

The temporary-directory override allowed the version command to run, but other home-relative Ansible settings still caused a nonfatal warning. I removed the temporary directory afterward. I did not change the restricted account's home directory, default shell, or the permissions of `/`.

This was an additional learning exercise, not proof that all Ansible operations work under every restricted system account.

## Final verification after the lab reset

The refreshed challenge required Ansible 4.7.0. I verified the community package version and tested the executable under both root and Thor.

### Root

```bash
whoami
hostname
pip3 show ansible | grep '^Version:'
command -v ansible
ansible --version
```

Selected observed output:

```text
root
jump-host
Version: 4.7.0
/bin/ansible
ansible [core 2.11.12]
```

### Thor

```bash
su - thor
whoami
ansible --version
pip3 show ansible | grep '^Version:'
```

Selected observed output:

```text
thor
ansible [core 2.11.12]
executable location = /usr/local/bin/ansible
Version: 4.7.0
```

The two accounts found Ansible by name through their respective login environments. Both reported the required community package version and the same core version. These results are consistent with the executable accessibility approach investigated earlier; the detailed symlink and `nobody` diagnostic outputs came from the original instance.

| Acceptance criterion | Result |
| --- | --- |
| Install on `jump-host` | Passed |
| Install using pip3 only | Passed |
| Match refreshed package version 4.7.0 | Verified |
| Ansible executable available to Thor and root | Verified |
| KodeKloud evaluation | Passed |

The final instance was tested with Thor and root, not every individual account. No inventory, playbook or managed-node connectivity test was required or performed as part of this challenge.

## Evidence

The screenshot below records the successful KodeKloud evaluation, jump-host environment inspection, and the final pinned `pip3` installation command. The browser chrome, desktop and lab reference identifier were removed or redacted for publication. The final account-specific verification outputs are recorded in the preceding section.

![Day 8 successful KodeKloud evaluation and Ansible installation](screenshots/01-kodekloud-completion.png)

## Engineering takeaways

- Verify installation, executable discoverability, permissions and runtime requirements independently.
- Inspect the actual PATH and test absolute paths before reinstalling software.
- Version-pin dependencies when a specific release is required, and distinguish the community package version from its core engine version.
- Verify changes under different user accounts rather than assuming a successful installation is globally accessible.
- Use narrowly scoped temporary directories instead of relaxing filesystem permissions to accommodate a restricted account.
- Record lab resets and changes in requirements so the documentation does not mix evidence from separate environments.

## Production considerations

This challenge deliberately uses historical Ansible releases and privileged pip installation in a disposable lab. In a production environment, use a supported Ansible release, an isolated and managed Python environment, reproducible dependency specifications, and a centrally managed executable path. Avoid manually placing links in package-manager-owned directories unless the platform's operational policy permits it. Do not modify restricted service accounts merely to make an administrative tool run under them.

## References

- [Ansible 4.7.0 on PyPI](https://pypi.org/project/ansible/4.7.0/)
- [Ansible 4.10.0 on PyPI](https://pypi.org/project/ansible/4.10.0/)
- [pip install documentation](https://pip.pypa.io/en/stable/cli/pip_install/)
- [Ansible configuration settings](https://docs.ansible.com/ansible/latest/reference_appendices/config.html)
