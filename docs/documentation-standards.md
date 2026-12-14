# Lab documentation standards

1. Attempt the lab independently and read the actual requirements.
2. Record the relevant environment and commands actually executed, including errors and corrections where useful.
3. Verify the resulting system state independently, then submit to the platform validator.
4. Write an original explanation of the commands, design decisions, and production relevance. Distinguish guided work from independent extensions.
5. Save only necessary, permitted, sanitized evidence. Prefer copyable terminal output plus one or two screenshots. Use relative image links and descriptive alt text.
6. Include scripts, manifests, or configuration files if useful. Explain prerequisites, execution, validation, and cleanup where relevant.
7. Review `git status`, `git diff --cached`, and each staged image before committing.
8. Update the root lab index and progress only after verification; never invent successful results or incidents.

## Naming conventions

- Labs: `labs/day-NNN-short-topic/README.md`
- Screenshots: `screenshots/01-verification.png`, `screenshots/02-lab-completed.png`
- Commits: `docs(day-001): document Linux user setup and verification`
- Use a concise command/output code block and do not include credentials or real secrets.

## Definition of done

The task is complete, the platform result is accurately recorded, verification is documented, evidence is sanitized, the write-up is readable, and the root index reflects the actual status. If validation fails, record it honestly and leave the status incomplete.
