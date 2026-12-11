# Development and change-log rules

GitHub is the source of truth for the FNV iOS port. All code, fixes, build configuration, decisions, and project progress must be recorded there.

## Before changing code
- Read `ROADMAP.md`, `docs/IOS_PORT_STATUS.md`, and the relevant GitHub issue.
- For non-trivial work, create or update a GitHub issue describing the goal and acceptance criteria.
- Keep work on the iOS port branch and use focused commits.

## For every change
1. Commit the actual source/configuration changes to GitHub.
2. Use a commit message describing the change and reason.
3. Add a dated entry to `docs/DEVELOPMENT_LOG.md` recording the change and test result.
4. Update `CHANGELOG.md` for user-visible features, fixes, and build changes.
5. Update `ROADMAP.md` and `docs/IOS_PORT_STATUS.md` when milestone status changes.
6. Link relevant commits, pull requests, issues, and CI runs.
7. Separate **compiled**, **tested on simulator**, **tested on physical device**, and **playable** status. Never conflate them.

## Pull requests and CI
- Keep implementation on a pull request until reviewed/merged.
- CI should build from public source and non-proprietary dependencies only.
- Record failed build diagnostics and the fix in the development log.
- Never describe a build as successful unless the workflow completed successfully and the artifact exists.
- Do not claim a physical-device test unless the user has supplied results or the device test was actually performed.

## Protected local inputs
Never commit, attach to GitHub issues, upload to CI, or share:
- Original or decrypted `FalloutNV.exe`.
- The game's `Data/` folder or its archives/assets.
- User saves, profile/configuration data, Apple signing certificates, or provisioning profiles.

Generated `gen/` C files and generated memory images must never enter this public repository, its CI, or public issue/PR artifacts. Under the user's explicit authorization, generated sources and compiled game artifacts may be committed/uploaded only to their private `fnv_recomp_ps5` repository and private Actions artifacts. This does not permit uploading the original executable, Data, saves, profiles, or credentials.

The iOS app may import the user's own files into its private app container. This repository must contain only code that reads/processes those files locally, not copies of the files themselves.

## Documentation locations
- `CHANGELOG.md`: user-visible features and fixes.
- `ROADMAP.md`: current milestone, upcoming work, blockers and status.
- `docs/DEVELOPMENT_LOG.md`: dated technical changes, failed builds, fixes, and evidence.
- `docs/IOS_PORT_STATUS.md`: concise verified facts and remaining technical gates.
- GitHub Issues: acceptance criteria and task-level discussion.
