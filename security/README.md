# Aetron Security: Source Code Protection

**Goal:** minimize *new* unauthorized distribution of proprietary
algorithms, designs, research datasets and secrets.

## Deployed local controls

`source_protection.py` enforces three rules:

1. **Staged guard:** inspect actual Git index bytes for protected paths,
   genuine-looking secrets and unusually large text payloads; scanning
   the working-tree copy alone can miss staged secrets. Force-adding
   ignored private files does not bypass it.
2. **Private-remote guard:** before any push, verify GitHub API says
   the destination repository is **private**. Public, unsupported,
   inaccessible or offline targets fail closed. Current Aetron GitHub
   repository is PUBLIC, so this intentionally blocks pushing.
3. **Tracked CI audit:** reject protected file paths and supported
   credentials in the index after checkout. This detects exposures
   but **cannot prevent the initial public push**; the local pre-push
   hook and a private Git remote are required for that.
   The CI source-protection job now also fails while GitHub reports
   the repository is PUBLIC (or its privacy is unverifiable). The
   server check runs **after** uploaded bytes have arrived and is not
   a substitute for origin privacy.

The hook installer creates two executable Git hooks in the **common
`.git/hooks` directory shared by every worktree**. It refuses to
overwrite existing custom hooks and is idempotent.

### Commands

```bash
python3 security/install_hooks.py --repo .
python3 security/source_protection.py staged --repo .
python3 security/source_protection.py tracked --repo .
python3 security/source_protection.py push --repo . --remote-url https://github.com/DB-Ducbao113/Aetron.git
python3 -m unittest discover -s security -p 'test_*.py' -q
```

The last push command is **expected to exit 2** while GitHub remains
PUBLIC. The hooks will also reject `git push --dry-run` if the
destination is public. Local hooks can be bypassed; there is no claim
that every possible Git client or upload path is blocked.

## Priority after local rollout

| Priority | Requirement | State |
| --- | --- | --- |
| Critical | Make the source-bearing repository private or migrate proprietary code into a separately controlled private repository | **BLOCKED — owner decision; existing public copies remain** |
| High | Enable provider-side secret scanning, push protection, and protected branch/ruleset checks where available | On 2026-12-11 GitHub reports secret scanning ENABLED and push protection ENABLED; **0 rulesets and main branch protection absent** |
| High | Restrict collaborators to minimum permissions; enforce MFA; review PAT and integration scopes | Not reviewed; no access mutations |
| High | Split original source/server algorithms from public UI demos; never include source maps or original input data in public HTML/ZIP | Local Algorithm Lab redacted preview/guard implemented; project-wide release scan incomplete |
| Medium | For Android/iOS Flutter releases, evaluate `--obfuscate --split-debug-info=<private-path>`, test crash symbolication and store symbols privately | Planned; not enabled or release-tested here. Mobile code is still reverse-engineerable |
| Medium | Independent Gitleaks/Trivy audit of full Git history, review and rotate any exposed secrets | Existing CI contains Trivy scanning, but historical complete audit/rotation not verified |
| Medium | Owner-tagged delivery ledger, per-recipient watermark for controlled previews, evidence of publication consent | Local Algorithm Lab provenance exists; not proof of authorship |

## Limitations

- GitHub already publicly exposes some Aetron history. A local hook
  does not remove public code, forks, clones or caches.
- A file legitimately delivered to a browser can always be copied.
  Thus only distribute redacted previews, rendered derivatives or
  authenticated responses that omit protected algorithms.
- Regex secret scanning is intentionally narrow and does not
  substitute for full GitHub Secret Protection/Gitleaks.
- Watermarking protects provenance cues, **not confidentiality**.
- All owner-controlled remote administrative actions remain unchanged.

Related policies: `docs/defense/algorithm-lab/IP-PROTECTION.md`
and Agent Company OS `skills/security-engineer/references/source-code-protection.md`.
