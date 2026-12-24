# Bonsai

## Product architecture

Build the iPhone experience in SwiftUI under `ios/`. The Swift Mac companion in `mac/` serves authenticated, read-only requests in production. Put shared models and scheduling logic in `Shared/` (BonsaiKit).

Keep new product work in the native apps. The legacy web interface is maintenance-only. Preserve the existing comparison tests and manual rollback path.

## Product verification

For user-visible changes, use [`$verify`](.agents/skills/verify/SKILL.md) to exercise the affected journey, a realistic failure and recovery before claiming completion. Respect assessment-only requests. Use synthetic fixtures and reuse matching evidence. Report what was observed and distinguish simulator, integrated service and physical-device results. Keep live access, publication, distribution and Codex changes within their separately authorized scope.
