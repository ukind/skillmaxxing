# Changelog

All notable changes to this project will be documented in this file.

Changes are collected under `Unreleased` until they are assigned to a versioned release.

## [Unreleased]

### Changed

- Updated the native Claude Code installer and documentation to use `.claude/skills/agent-skills-system/` without modifying existing `CLAUDE.md` instructions.
- Clarified that the routing eval suite provides a repeatable measurement framework; model-backed trials are required to produce comparative results.
- Added Lovable as a supported harness with a minimal upload-ready skill archive and deterministic archive validation.

## [0.2.0] - 2026-07-17

### Added

- Added `CHANGELOG.md` so users have a conventional place to track repository changes.
- Added operational loops to the canonical skill for alignment, durable context, feedback/TDD, diagnosis, work packaging, and architecture deepening, adapted from useful patterns in `mattpocock/skills`.
- Added progressive mode and operational references for verification, context-state management, security and autonomy, tool design, and long-horizon work.
- Added 20 machine-readable routing eval cases with positive, negative, transition, security, and long-horizon coverage plus a grading rubric.
- Added deterministic skill validation, structured eval grading, installer integration tests, and GitHub Actions CI.
- Added `VERSION` metadata and a dated primary-source research record in `docs/SOURCES.md`.

### Changed

- Tightened the canonical mode packs in `agent-skills-system/SKILL.md` so each mode now defines a first move, required artifacts before leaving the mode, a switch signal, and hard no's.
- Updated the skill contract in `agent-skills-system/SKILL.md` to require routed tasks to state the current bottleneck, the mode's first move, the required artifact before switching, and the switch signal.
- Updated the skill contract in `agent-skills-system/SKILL.md` to include the chosen operational loop when one is relevant.
- Updated `README.md` to describe mode packs as execution contracts and to reflect the stronger routing expectations.
- Refactored the canonical skill into a compact router that loads detailed mode and operational guidance only when needed.
- Expanded the decision hierarchy to cover authority, safety, verifiability, and instruction provenance.
- Made parallelism conditional and budgeted, with explicit delegation ownership and result contracts.
- Extended the installer with non-destructive `--check` and backup-backed `--update` workflows for project and global installs.
- Updated OpenAI skill metadata and README guidance for the new eval-driven harness.
