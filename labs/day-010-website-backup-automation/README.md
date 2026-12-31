# Day 010: Website Backup Automation

**Date:** 2026-12-31  
**Domain:** Linux administration / Bash scripting / backup automation  
**Status:** Passed (KodeKloud confirmed successful completion).

## Objective

The xFusionCorp Industries production support team needed a reusable Bash script to archive static website content on App Server 1 and copy the archive to the Nautilus Storage Server. The local archive directory is temporary storage and is cleaned weekly, so a remote copy is required for later validation.

The script must be `/scripts/media_archive.sh`, run as `tony` without `sudo`, create `/archives/xfusioncorp_media.zip` from `/var/www/html/media`, and transfer the archive to `natasha@ststor01:/archives/` without interactive authentication. The ZIP package must already be installed before the script runs. The evaluator deletes both archives and runs the script once as the designated user. The Backup Server (`stbkp01`) is not involved.

## Environment

| Component | Observed value |
| --- | --- |
| Administrative entry point | `thor@jump-host` |
| Source server and user | `tony@stapp01` |
| Operating system on source | CentOS Stream 9 |
| Destination server and user | `natasha@ststor01` |
| Website source | `/var/www/html/media` |
| Script | `/scripts/media_archive.sh` |
| Local and remote archive path | `/archives/xfusioncorp_media.zip` |
| ZIP package | `zip-3.0-35.el9.x86_64` |
| SSH key type | Ed25519 |

## Architecture

```mermaid
flowchart LR
    J[Jump host: thor] -->|Administrative SSH| A[App Server 1: tony]
    A --> B[media_archive.sh]
    C[/var/www/html/media/] --> B
    B -->|zip -r| D[Local ZIP archive]
    D -->|SCP with SSH key| E[Storage Server: natasha]
    E --> F[Remote ZIP archive]
    D --> G[SHA-256 comparison]
    F --> G
```

The jump host was used to access App Server 1; it was not part of the archive transfer. Tony's private key remained on App Server 1, and his public key was installed in Natasha's remote account.

## Implementation and troubleshooting

### 1. Connect and inspect the source server

From the jump host:

```bash
whoami
hostname
ssh tony@stapp01
```

On App Server 1:

```bash
whoami
hostname
cat /etc/os-release
ls -ld /scripts /archives /var/www/html/media
ls -la /var/www/html/media
ls -la ~/.ssh
```

Relevant observed output:

```text
tony
stapp01
PRETTY_NAME="CentOS Stream 9"
drwxrwxrwx 2 root root 4096 Dec 31 10:31 /archives
drwxrwxrwx 2 root root 4096 Dec 31 10:31 /scripts
drwxr-xr-x 2 root root 4096 Dec 31 10:31 /var/www/html/media
-rw-r--r-- 1 root root    0 Dec 31 10:31 .gitkeep
-rw-r--r-- 1 root root   39 Dec 31 10:31 index.html
ls: cannot access '/home/tony/.ssh': No such file or directory
```

The pre-existing permissions allowed Tony to create files in `/scripts` and `/archives` and read the website content. No directory permissions were changed. The missing `.ssh` directory indicated there was no key pair in Tony's default SSH directory.

### 2. Verify ZIP availability and correct an RPM syntax error

I initially ran:

```bash
rpm -r zip
sudo rpm -r zip
```

Both returned:

```text
rpm: arguments to --root (-r) must begin with a /
```

**Cause:** `-r` selects an alternative filesystem root; it does not query an installed package. Adding `sudo` cannot correct invalid syntax.

**Correction:**

```bash
rpm -q zip
command -v zip
```

Observed output:

```text
zip-3.0-35.el9.x86_64
/usr/bin/zip
```

ZIP was already installed, so no package installation was necessary. If it had been missing, the appropriate CentOS command would have been `sudo dnf install zip`, outside the script.

![Environment inspection and RPM troubleshooting](screenshots/01-environment-inspection.png)

### 3. Configure passwordless SSH from Tony to Natasha

On App Server 1, as Tony (not root or Thor):

```bash
ssh-keygen -t ed25519
ls -la ~/.ssh
```

I accepted the default key path and left the passphrase empty for unattended operation in this controlled lab. The command created the `.ssh` directory and the key pair.

Observed permissions:

| File or directory | Owner | Mode |
| --- | --- | --- |
| `~/.ssh` | `tony:tony` | `700` |
| `~/.ssh/id_ed25519` | `tony:tony` | `600` |
| `~/.ssh/id_ed25519.pub` | `tony:tony` | `644` |

I installed only the public key on the Storage Server:

```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub natasha@ststor01
```

The first connection prompted for host-key acceptance and Natasha's password. The installation reported:

```text
Number of key(s) added: 1
```

I then tested non-interactive access and inspected the destination directory:

```bash
ssh -o BatchMode=yes natasha@ststor01 'hostname && whoami && ls -ld /archives'
```

Observed output:

```text
ststor01
natasha
drwxrwxrwx 2 root root 4096 Dec 31 10:31 /archives
```

`BatchMode=yes` prevents interactive authentication prompts; it does not configure authentication by itself. The successful test established that the connection could run without a password prompt. The remote directory was already writable by Natasha.

![SSH key generation and passwordless authentication](screenshots/02-passwordless-ssh-configuration.png)

### 4. Write the Bash script

```bash
vi /scripts/media_archive.sh
cat /scripts/media_archive.sh
```

The exact script used in the lab is also included in [scripts/media_archive.sh](scripts/media_archive.sh).

```bash
#!/bin/bash

set -e

zip -r /archives/xfusioncorp_media.zip /var/www/html/media

scp -o BatchMode=yes /archives/xfusioncorp_media.zip natasha@ststor01:/archives/
```

| Script component | Purpose |
| --- | --- |
| `#!/bin/bash` | Select Bash as the interpreter for direct execution. |
| `set -e` | Exit on a failed command in this simple sequential script, avoiding a transfer after a failed ZIP operation. |
| `zip -r` | Recursively include the source directory and its files, including hidden files. |
| `scp` | Transfer the archive securely over SSH. |
| `-o BatchMode=yes` | Fail instead of prompting for interactive authentication. |

The script uses absolute paths and contains no `sudo`. It relies on the package and SSH setup performed beforehand.

### 5. Validate syntax and grant execute permission

```bash
bash -n /scripts/media_archive.sh
echo $?
ls -l /scripts/media_archive.sh
chmod u+x /scripts/media_archive.sh
ls -l /scripts/media_archive.sh
```

Observed output (selected):

```text
0
-rw-r--r-- 1 tony tony 162 Dec 31 10:42 /scripts/media_archive.sh
-rwxr--r-- 1 tony tony 162 Dec 31 10:42 /scripts/media_archive.sh
```

The syntax check succeeded, but syntax alone does not establish functionality. The script initially had mode `644`, without execute permission. `chmod u+x` added execute permission only for the owner, resulting in mode `744`.

### 6. Execute as Tony

```bash
/scripts/media_archive.sh
echo $?
```

Observed output (transfer line abbreviated):

```text
  adding: var/www/html/media/ (stored 0%)
  adding: var/www/html/media/index.html (stored 0%)
  adding: var/www/html/media/.gitkeep (stored 0%)
xfusioncorp_media.zip    100%    595    1.6MB/s    00:00
0
```

The archive was created and transferred without a password prompt. The exit status was `0`. The entries were stored without compression, which is normal for small files that do not benefit from compression. ZIP metadata explains why the archive is larger than the 39 bytes of original file content.

## Functional verification

### 1. Confirm both archives exist

```bash
ls -lh /archives/xfusioncorp_media.zip
ssh -o BatchMode=yes natasha@ststor01 'ls -lh /archives/xfusioncorp_media.zip'
```

Observed output:

```text
-rw-r--r-- 1 tony tony 595 Dec 31 10:43 /archives/xfusioncorp_media.zip
-rw-r--r-- 1 natasha natasha 595 Dec 31 10:43 /archives/xfusioncorp_media.zip
```

### 2. Inspect contents and test archive integrity

```bash
unzip -l /archives/xfusioncorp_media.zip
unzip -t /archives/xfusioncorp_media.zip
```

The listing contained the directory entry `var/www/html/media/` and both website files (`index.html`, 39 bytes; `.gitkeep`, 0 bytes). The integrity test returned:

```text
    testing: var/www/html/media/      OK
    testing: var/www/html/media/index.html   OK
    testing: var/www/html/media/.gitkeep   OK
No errors detected in compressed data of /archives/xfusioncorp_media.zip.
```

### 3. Compare SHA-256 checksums

```bash
sha256sum /archives/xfusioncorp_media.zip
ssh -o BatchMode=yes natasha@ststor01 'sha256sum /archives/xfusioncorp_media.zip'
```

Both commands returned the same observed hash:

```text
ff4a911ac0f1ef65a1b3e9ba2abb7602321217e522c007c5a597c48b081017c0  /archives/xfusioncorp_media.zip
```

Matching SHA-256 hashes provide extremely strong evidence that both files have identical contents. This is stronger than comparing file sizes alone. The hash is specific to the observed archive, not a fixed expected hash for every future run.

### Acceptance checklist

| Check | Result |
| --- | --- |
| ZIP installed before script execution | Passed |
| Correct script path and owner execute permission | Passed |
| No sudo inside script | Passed |
| Passwordless SSH from Tony to Natasha | Passed |
| Script execution exit status | 0 |
| Local and remote archive size | 595 bytes each |
| Source files included | Passed |
| ZIP integrity test | Passed |
| SHA-256 comparison | Matched |
| KodeKloud automated evaluation | Passed |

![Script execution, integrity checks and successful evaluation](screenshots/03-execution-and-verification.png)

## Troubleshooting summary

| Issue or observation | Diagnosis | Resolution |
| --- | --- | --- |
| `rpm -r zip` failed, including with sudo | Incorrect RPM option | Used `rpm -q zip` |
| Default `.ssh` directory missing | No existing default key directory | Generated Tony's Ed25519 key pair |
| Script initially mode `644` | Owner lacked direct execute permission | Added owner execute permission using `chmod u+x` |
| ZIP entries displayed `stored 0%` | No useful compression for these small files | No change required; validated archive with `unzip -t` |

## Engineering takeaways and production considerations

- Inspect dependencies, identities and permissions before writing automation. A successful command is not necessarily a successful task; verify the resulting artifacts.
- Keep private keys on their source system. For production, use managed credentials or protected keys with appropriately restricted access, rotation and verified host identities. Do not commit private keys or passwords to GitHub.
- The lab's existing world-writable directories were sufficient for the exercise, but production directories should be restricted to authorized accounts or groups.
- `zip -r` updates an existing archive and may retain entries removed from the source. The lab evaluator deletes the existing archives; a production design should create fresh archives, use safe staging and atomic replacement where appropriate, and handle failures explicitly.
- A single fixed filename does not provide historical retention. Production backups should have retention policies, logging, monitoring, restricted storage and periodic restore tests.
- No scheduler was configured and no full restoration test was performed. Archive integrity and successful remote transfer were verified, not end-to-end disaster recovery.

## Five-sentence summary

I inspected App Server 1 and verified that ZIP and the required directory permissions were available. I configured Ed25519 key-based SSH authentication from Tony to Natasha on the Storage Server. I wrote a Bash script that creates a ZIP archive and transfers it using SCP without interactive password prompts. I checked the script syntax, granted owner execute permission, and executed it as Tony without sudo. Finally, I verified both archives, tested their contents and integrity, compared SHA-256 hashes, and passed the KodeKloud evaluation.

## Evidence and references

The screenshots are cropped to remove desktop/browser chrome; internal IP addresses, SSH fingerprints and the lab reference ID are obscured for publication. No key material or actual website archive is included in this repository folder.

Local manual pages for further study: `man rpm`, `man zip`, `man unzip`, `man ssh-keygen`, `man ssh-copy-id`, `man ssh_config`, `man scp`, `man bash`, `man sha256sum`.
