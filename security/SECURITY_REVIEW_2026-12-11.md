# Aetron Source Code Protection — implementation and residual-risk report

**Reviewed:** 11 December 2026. **Target:** Agent Company OS Security
controls plus Aetron source repository and Algorithm Lab distribution.

## Verified repository security state

The authenticated GitHub metadata check for
`DB-Ducbao113/Aetron` returned:

| Control | Actual state |
| --- | --- |
| Repository visibility | **PUBLIC — critical exposure** |
| Default branch | `main` |
| Secret scanning | Enabled |
| Secret push protection | Enabled |
| Repository rulesets | **None (0)** |
| `main` branch protection | **Not configured (GitHub HTTP 404)** |

The public source and commit history can already be downloaded.
Changing visibility later does not revoke previously downloaded copies
or necessarily make all former public forks private. No GitHub remote
setting, collaborator access, token or repository history was changed.

## Controls implemented

1. `security/source_protection.py` scans **Git staged blobs** and
   protected paths, rejecting force-added private HTML, internal research
   assets, archive/source maps and high-confidence credential patterns.
   It never includes extracted credential bytes in error logs.
2. A strict **private-only remote gate** uses authenticated GitHub API
   metadata on each push attempt. Public, unsupported or unverifiable
   destinations return exit code 2.
3. The common Git directory contains managed executable
   `pre-commit` and `pre-push` hooks. They cover the linked Aetron
   worktrees. Existing hooks were checked and none were overwritten.
   The installer is idempotent. Local Git hooks are bypassable and
   are **not** proof of server-side enforcement.
4. `.github/workflows/ci.yml` has a `source-protection` job that
   requires private visibility and checks tracked private source/secret
   exposure with independent negative tests. CI cannot prevent an
   initial public push; it can only fail afterward unless a provider
   ruleset enforces required checks before merge.
5. Agent Company OS Security Engineer and Web Asset Security specialist
   now route proprietary source requests through the SEC-SOURCE
   seven-point checklist with explicit source, Git, web and AI-agent
   trust boundaries. ACO's packaged plugin includes the policy.
6. Aetron's Algorithm Lab already maintains a separate source-free
   public design mock, and its full study HTML remains private and
   watermarked. Its `guard_publish.py` rejects the original.

## Verified negative cases

- Force-adding private Algorithm Lab HTML to a Git index is rejected.
- Adding synthetic GitHub/AWS/Google/OpenAI/private-key material is
  detected; logs do not display secret values.
- Modifying a working copy *after* staging does not evade the guard.
- Staged source-map files are rejected.
- Unknown/public push remotes are rejected; synthetic private remote
  is allowed in the unit-test fake.
- Existing custom Git hooks are not replaced.
- The real Aetron common `pre-commit` returned PASS with no staged
  changes, while the real `pre-push` hook for the PUBLIC GitHub origin
  returned **exit code 2** as designed.
- The tracked-tree audit covers existing repository files, and the
  CI job contains a visibility failure gate and secret/source scan.

## Security limitations and remaining decisions

**Critical / unresolved:** Aetron is still PUBLIC. Until a private
remote is established, the new developer hook intentionally prevents
Git pushes. The desired permanent privacy setting and any possible
split into a separate private proprietary-code repository are
owner-controlled decisions.

**High / unresolved:** No provider-side branch protection or rulesets
were observed, so local hooks can be bypassed by a user/tool and the
new CI job is not yet a server-enforced pre-merge requirement. Configuring
server-enforced rules, collaborator permissions and SSH/PAT scopes
requires separate authorized administrative work.

**High / incomplete:** Full Git history has not been proven free of
historic leaked credentials. GitHub scanning is enabled, but its
coverage is limited to supported findings; any confirmed exposure
requires credential revocation and rotation.

**Mobile app:** Dart `--obfuscate --split-debug-info` for Android/iOS
release builds is a possible defense in depth, not an irreversible
code-copying prohibition. It has **not** been activated or tested here;
some GPS functionality must remain on-device for offline recording.

**Fundamental boundary:** Anyone who can view full source or receive
client-side code can copy it. Watermarks, CSS restrictions and code
obfuscation do not guarantee secrecy. Keep high-value originals
undistributed and enforce access on the server.

**Delivery:** Local scripts, hook files and documentation verified. No
product algorithm refactor, Git commit, push, history rewrite or
repository visibility change was performed.
