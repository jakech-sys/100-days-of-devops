# GitHub Connectivity and SSH Authentication on Windows

**Date:** December 14, 2026  
**Scope:** Workstation setup (outside the 100 official KodeKloud labs)  
**Outcome:** Repository cloned successfully using SSH over TCP port 443.

## Incident

An HTTPS clone of the portfolio repository failed with `Recv failure: Connection was reset`. The objective was to restore secure Git access without disabling certificate verification.

## Diagnostic evidence

| Test | Observed result | Interpretation |
| --- | --- | --- |
| `ping github.com` | Four replies, 0% ICMP loss | Hostname resolved and ICMP connectivity worked |
| `Test-NetConnection github.com -Port 443` (PowerShell) | `TcpTestSucceeded : True` | TCP connectivity was available |
| `curl.exe -I https://www.microsoft.com` | HTTP 200 | HTTPS worked for another destination |
| `curl.exe -vI https://github.com` | TLS handshake failed with connection reset | Failure occurred before HTTP communication |
| `curl.exe -vI --tlsv1.2 --tls-max 1.2 https://github.com` | HTTP 200 | TLS 1.2 worked for this test |
| `netsh winhttp show proxy` | Direct access | No WinHTTP proxy configured |
| `Test-NetConnection ssh.github.com -Port 443` (PowerShell) | `TcpTestSucceeded : True` | Alternative SSH endpoint was reachable |
| Initial SSH authentication | `Permission denied (publickey)` | No acceptable client identity was used |

## Remediation

A dedicated Ed25519 key pair was generated and its public key registered with GitHub. An explicit SSH authentication test on port 443 succeeded. Inspection with `ssh -G github.com` then revealed that the intended client configuration was not active: the file had been saved as `config.txt` instead of `config`.

Renaming the file corrected the configuration. The effective configuration was:

```ssh-config
Host github.com
    HostName ssh.github.com
    User git
    Port 443
    IdentityFile ~/.ssh/github_jakech
    IdentitiesOnly yes
```

## Verification

`ssh -T git@github.com` returned:

```text
Hi jakech-sys! You've successfully authenticated, but GitHub does not provide shell access.
```

The repository was subsequently cloned using:

```bash
git clone git@github.com:jakech-sys/100-days-of-devops.git
```

Git received all three remote objects successfully. `git remote -v` confirmed the SSH origin for fetch and push. `git status` confirmed branch `main` was up to date with `origin/main` and the working tree was clean.

## Findings and limitations

- The incorrect SSH configuration filename was confirmed and corrected.
- SSH over port 443 provided a verified workaround for the HTTPS failure.
- The underlying cause of the default TLS handshake reset was not established; TLS 1.2 success alone does not prove a TLS 1.3 defect.
- Successful cloning verifies read access; push access must be verified separately.

## Engineering lessons

ICMP reachability, TCP connectivity, TLS negotiation, and application authentication are distinct checks. Effective client configuration should be verified rather than assumed. SSH host authentication and client public-key authentication serve different purposes. Private keys and raw HTTP session cookies must not be published. No certificate verification settings were weakened during remediation.

## References

- [GitHub: Using SSH over the HTTPS port](https://docs.github.com/en/authentication/troubleshooting-ssh/using-ssh-over-the-https-port)
- [GitHub: Testing your SSH connection](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/testing-your-ssh-connection)
