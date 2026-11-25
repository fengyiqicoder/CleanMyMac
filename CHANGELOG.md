# Changelog

All notable changes to CleanMyMac.

## [Unreleased]

### Fixed
- `chrome_code_sign_clone.sh` never cleaned under Chrome 158: its helpers run from /Applications and keep no clone open, so "Chrome running, no clone in lsof" skipped the module while clones piled up (34 in a month). It now keeps the newest clone instead. `MODULE_KEEP_CMD` gets `MODULE_PATHS` as `$1...`.
- diskmap no longer labels an in-use iOS simulator runtime auto-safe: `/Library/Developer/CoreSimulator/Volumes` is never-touch and `…/Caches/dyld`, `…/Images` are review, all noting `xcrun simctl runtime delete`; `~/Library/Developer/CoreSimulator/Devices` is review (use `xcrun simctl delete/erase`). The `/Developer/` heuristic now only covers `~/Library/Developer` (it also caught `/Library/Developer/CommandLineTools` and `~/Developer`).
- diskmap `--json`: `description` no longer has the row name glued on.
- `load_module` checks syntax with `bash -n` first — bash 3.2 exited the whole shell on a broken module.

### Changed
- **Repo layout follows the [Agent Skills](https://agentskills.io/) spec.** Skill source moved from `src/` to `skills/cleanmymac/`, so `SKILL.md` lives at the standard path that `npx skills add fengyiqicoder/CleanMyMac` (and skills.sh) expects. `install.sh`, tests, and docs updated accordingly — no functional change.

### Added
- `chrome_code_sign_clone.sh` (low risk): stale Chrome.app clones under `/var/folders/…/X/com.google.Chrome.code_sign_clone`. Keeps the clone a running Chrome uses (lsof); reports freed space as the df delta because clones share APFS blocks (33 GB by du freed 4.2 GB).
- `mysql_err_logs.sh` (review): `*.err` logs in the Homebrew MySQL data dirs only — databases untouched.
- Module spec: `MODULE_KEEP_CMD` (in-use targets to skip, fail closed), `MODULE_MEASURE=df`, and glob entries (`…/*.err`) in `MODULE_PATHS`.
- Whitelist: `$DARWIN_USER_DIR` prefix token and glob lines (whole-path match, no prefix rule).
- `skills.sh.json` at the repo root — display config for the [skills.sh](https://skills.sh/fengyiqicoder/CleanMyMac) directory page.
- README: install-via-skills.sh instructions and badge.

## [0.1.0] — 2026-05-22

Initial public release.

### Added
- **51 cleanup modules** covering system caches, logs, trash, aged Downloads, APFS snapshots, diagnostic reports, Xcode (Derived Data, Archives, Device Support, Simulators, iOS backups), Homebrew, Docker, package managers (npm, yarn, pnpm, bun, pip, poetry, pyenv, cargo, go, gradle, maven, composer, nuget, conan, gem), IDEs (JetBrains, Android Studio, VS Code), Adobe, browsers (Chrome, Safari, Firefox, Edge, Brave, Arc, Chromium), social/chat (Slack, Discord, Teams, Telegram, Obsidian), cloud sync (Dropbox, Google Drive), games (Steam, Minecraft, Lunar Client), DNS cache and inactive-memory purge.
- **9 Smart Advisor heuristics**: Local AI models (Ollama, HuggingFace, LM Studio), VM disks (Parallels, VMware, UTM, VirtualBox), old iOS backups, stale `node_modules`, stale Python envs (venv + conda), IDE workspace storage, chat-app downloaded media, orphaned `Application Support`, generic large-folder fallback.
- **Scheduled auto-run** via macOS `launchd` — weekly / biweekly / monthly / custom presets with scope and notification options.
- **`safe_rm()` whitelist enforcement** — every delete checks against `whitelist.txt`. Enforcement test verifies 33 known-safe paths allowed + 22 sensitive paths rejected.
- **218+ test assertions** across 5 test files.
- **Claude Code skill discoverability** via `src/SKILL.md` frontmatter.

### Security
- `docker volume prune` is grep-banned at module-validation build time.
- No `sudo` without explicit `--with-sudo` consent.
- Browser cookies, login data, history, bookmarks, and preferences are explicitly excluded from all cache-clearing modules.
- iCloud Drive, Mail, Messages, Keychain, SSH/GPG/AWS credentials are never touched.

[0.1.0]: https://github.com/fengyiqicoder/CleanMyMac/releases/tag/v0.1.0
