# Day 009: Troubleshoot and Restore MariaDB

**Date:** 2026-12-30  
**Domain:** Linux administration / database operations / incident troubleshooting  
**Status:** Passed (KodeKloud confirmed successful completion).

## Objective

The Nautilus application in the Stratos Datacenter was unable to connect to its database. The production support team identified that MariaDB was down. My task was to investigate the service failure, identify the cause, restore the database service, and verify that it was operational.

## Environment

| Component | Observed value |
| --- | --- |
| Jump host | `jump-host` (`thor`) |
| Database server | `stdb01` (`peter`) |
| Operating system | CentOS Stream 9 |
| Database version | MariaDB 10.5.29 |
| Service unit | `mariadb.service` |
| Service user and group | `mysql:mysql` |
| Data directory | `/var/lib/mysql` |
| Error log | `/var/log/mariadb/mariadb.log` |
| Runtime directory | `/run/mariadb` |
| TCP port | 3306 |

## Technical concepts

- **MariaDB:** A relational database management system that stores data and processes SQL queries.
- **systemd:** A Linux service manager. `systemctl` controls and inspects services, while `journalctl` retrieves journal entries.
- **PID file:** A file containing the process identifier of a running program. MariaDB needed to create its PID file during startup.
- **Runtime directory:** `/run` holds transient runtime files. Its contents are normally recreated after a reboot on a conventional Linux system.
- **Directory permissions:** Write and execute permissions on a directory allow an authorized user to create entries in it. Mode `755` grants these permissions to the owner, but not to the group or others.
- **Least privilege:** Grant a service only the access necessary for its operation rather than making a directory writable by everyone.

## Implementation and troubleshooting

### 1. Connect to the database server and inspect the environment

```bash
whoami
hostname
ssh peter@stdb01
whoami
hostname
cat /etc/os-release
sudo systemctl status mariadb
```

Relevant observed output:

```text
thor
jump-host
peter
stdb01
PRETTY_NAME="CentOS Stream 9"
Loaded: loaded (/usr/lib/systemd/system/mariadb.service; disabled; preset: disabled)
Active: inactive (dead)
```

The service unit existed, but MariaDB was not running. `disabled` described its boot-time enablement, not its current runtime state. It did not establish why the service was stopped.

![Initial service inspection](screenshots/01-initial-service-inspection.png)

### 2. Inspect the system journal and attempt startup

```bash
sudo journalctl -u mariadb -n 30 --no-pager
```

Observed output:

```text
-- No entries --
```

With no available journal entries for the service, I attempted to start it and inspected the resulting status and logs.

```bash
sudo systemctl start mariadb
sudo systemctl status mariadb
sudo journalctl -u mariadb -n 30 --no-pager
```

Startup failed with:

```text
Job for mariadb.service failed because the control process exited with error code.
Active: failed (Result: exit-code)
Main PID: 45922 (code=exited, status=1/FAILURE)
```

Both preliminary startup commands (`mariadb-check-socket` and `mariadb-prepare-db-dir`) returned success, but the main database process exited with status 1. The journal also recorded database initialization during the first attempt. It did not reveal the specific reason for the main process failure, so I moved to MariaDB's own error log.

![Startup failure and journal investigation](screenshots/02-startup-failure-and-diagnosis.png)

### 3. Locate and inspect the MariaDB error log

```bash
sudo grep -inE 'log[-_]error|datadir' /etc/my.cnf /etc/my.cnf.d/*.cnf
sudo tail -n 30 /var/log/mariadb/mariadb.log
```

Observed configuration:

```text
/etc/my.cnf.d/mariadb-server.cnf:17:datadir=/var/lib/mysql
/etc/my.cnf.d/mariadb-server.cnf:19:log-error=/var/log/mariadb/mariadb.log
```

The decisive error log entries were:

```text
2026-12-30 13:28:40 0 [ERROR] mariadbd: Can't create/write to file '/run/mariadb/mariadb.pid' (Errcode: 13 "Permission denied")
2026-12-30 13:28:40 0 [ERROR] Can't start server: can't create PID file: Permission denied
```

The database process had progressed through InnoDB initialization and socket creation, but could not create its PID file. This narrowed the investigation to the runtime directory and the identity of the service process.

### 4. Identify the root cause

```bash
systemctl show mariadb -p User -p Group
sudo ls -ld /run/mariadb
sudo ls -la /run/mariadb
```

Observed output:

```text
User=mysql
Group=mysql
drwxr-xr-x 2 root mysql 40 Dec 30 10:36 /run/mariadb
```

The directory listing showed no existing PID file. The directory belonged to `root:mysql` and had mode `755`.

| Permission category | Permissions | Can create files? |
| --- | --- | --- |
| Owner (`root`) | `rwx` | Yes |
| Group (`mysql`) | `r-x` | No |
| Others | `r-x` | No |

MariaDB ran as `mysql`, which lacked write permission on the runtime directory. The incorrect ownership explained the permission-denied error. The origin of that incorrect ownership was not established.

### 5. Apply the targeted correction

```bash
sudo chown mysql:mysql /run/mariadb
sudo ls -ld /run/mariadb
sudo systemctl start mariadb
sudo systemctl status mariadb
systemctl is-active mariadb
```

Observed output (selected lines):

```text
drwxr-xr-x 2 mysql mysql 40 Dec 30 10:36 /run/mariadb
Active: active (running) since Wed 2026-12-30 13:37:43 UTC
Main PID: 48403 (mariadbd)
Status: "Taking your SQL requests now..."
active
```

I changed the owner to `mysql` while retaining the existing group and mode `755`. This gave the service account the necessary write access without granting additional permissions to other users. I did not manually delete or reinitialize the database, modify its tables, or reinstall MariaDB.

## Functional verification

A running process alone does not prove that a database can accept and process requests. I checked recovery at multiple layers.

```bash
sudo ls -l /run/mariadb/mariadb.pid
sudo cat /run/mariadb/mariadb.pid
sudo ss -lntp | grep ':3306'
sudo mariadb-admin ping
sudo mariadb -e "SELECT 1;"
```

Observed output:

```text
-rw-rw---- 1 mysql mysql 6 Dec 30 13:37 /run/mariadb/mariadb.pid
48403
LISTEN 0      80                 *:3306            *:*    users:(("mariadbd",pid=48403,fd=19))
mysqld is alive
+---+
| 1 |
+---+
| 1 |
+---+
```

| Verification | Result | Status |
| --- | --- | --- |
| Runtime directory | `mysql:mysql`, mode `755` | Passed |
| Service state | `active (running)` | Passed |
| PID file | Created with ownership `mysql:mysql`, mode `660` | Passed |
| Process identity | PID `48403` matches systemd and socket output | Passed |
| TCP listener | MariaDB listening on port 3306 | Passed |
| Local database response | `mysqld is alive` | Passed |
| Read-only SQL query | `SELECT 1;` returned `1` | Passed |
| KodeKloud evaluation | Successful completion | Passed |

![Recovery, functional checks and successful KodeKloud evaluation](screenshots/03-recovery-and-verification.png)

## Errors and lessons learned

| Error or finding | Cause / interpretation | Correction or next step |
| --- | --- | --- |
| `system is-active crond` returned `command not found` | Incorrect command name and wrong service | Use `systemctl is-active mariadb` |
| `systemctl is-active crond` returned `inactive` | Queried the cron daemon rather than MariaDB | Focus on the affected `mariadb` service |
| Journal returned `-- No entries --` | No matching journal entries were available | Attempted startup and inspected new logs |
| `systemctl start mariadb` failed | Main process exited with code 1 | Located the database error log rather than repeatedly restarting |
| PID file creation failed with error 13 | `mysql` could not write to the root-owned runtime directory | Changed directory ownership with `chown mysql:mysql` |

## Root cause analysis (RCA)

The reported application outage was associated with MariaDB being unavailable. A controlled startup attempt exposed a PID file creation error. The MariaDB service ran as `mysql`, but `/run/mariadb` was owned by `root:mysql` with mode `755`. Changing ownership to `mysql:mysql` allowed the service to create its PID file and start successfully. Local service, process, network and SQL checks confirmed recovery.

The error log recorded the startup failure at **13:28:40 UTC**, and systemd recorded successful startup at **13:37:43 UTC** (9 minutes 3 seconds between those two recorded events). This is not the total incident duration, because the original outage start time is unknown.

## Command reference

| Command | Purpose |
| --- | --- |
| `systemctl status mariadb` | Inspect detailed service state and recent logs |
| `journalctl -u mariadb -n 30 --no-pager` | Read the latest 30 matching service journal entries |
| `grep -inE` | Search text using case-insensitive extended regular expressions and line numbers |
| `tail -n 30` | Read the final 30 lines of a file |
| `systemctl show mariadb -p User -p Group` | Inspect the configured service identity |
| `ls -ld` | Inspect a directory itself rather than its contents |
| `chown mysql:mysql /run/mariadb` | Change the runtime directory owner and group |
| `systemctl start mariadb` | Start MariaDB immediately |
| `systemctl is-active mariadb` | Check the current service state |
| `ss -lntp` | Inspect listening TCP sockets, numeric addresses and process information |
| `mariadb-admin ping` | Check local database responsiveness |
| `mariadb -e "SELECT 1;"` | Execute a simple SQL query and exit |

## Scope and production considerations

- The local database was verified and KodeKloud passed the lab. End-to-end connectivity from the application servers, application credentials, and application data integrity were not independently tested.
- The service remained `disabled` for automatic startup at boot. I did not change the boot-time policy because the lab asked for service recovery.
- The ownership change was applied to a runtime directory. Its persistence after reboot was not tested. In production, I would inspect the service unit and applicable systemd-tmpfiles rules, determine how the directory is created, and correct the persistent configuration if necessary under change control.
- The initial startup log reported database initialization. No assertion is made that pre-existing application data was preserved or that a full data recovery was performed.
- The screenshots are actual lab evidence, cropped to remove browser and desktop chrome, with the SSH address/fingerprint and task reference ID redacted where visible. The MariaDB error log excerpt above is transcribed from the observed terminal output; no separate screenshot of that excerpt was supplied.

## Engineering takeaways

I learned to distinguish a stopped service from a failed service, follow evidence from system logs to application logs, relate Linux directory ownership to a process's service account, and apply a narrowly scoped fix. I also learned to verify recovery at multiple layers rather than relying solely on `systemctl`.

**Observe -> Investigate -> Diagnose -> Fix -> Verify -> Document.**
