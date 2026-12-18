---
name: retrocore-media-lifecycle
description: Design or review media save, eject, replace, Undo, journal, recovery, and off-machine actions under Retrocore's local persistence contract.
license: MIT
compatibility: Requires repository context; run the focused .NET and DAP tests for the affected machine and media action.
metadata:
   portability: repository
   applicability: retrocore
   risk: local-write
   maturity: canary
   requires: none
   related: pre-pr-self-review
---

# Retrocore media lifecycle

Use when changing save, save-as, eject, insert, replace, record, revert, discard, Undo, crash recovery, kept media, confirmation, or actions on a stopped/off-machine session. Begin with the `MediaActions.Device` dispatcher in `src/Retrocore.Hosting/MediaActions.cs`, which branches save, revert, eject, insert, record and Undo; the retained-media helpers it uses in `src/Retrocore.Hosting/MediaActions.Kept.cs`; and its caller in `src/Retrocore.Debug/DebugSession.cs`. Preserve that ownership convention unless the design is deliberately changed.

## Local persistence contract

Retrocore is a single-user desktop app. With working local storage and checkpoints completing on schedule, a host
crash loses at most one checkpoint interval (30 seconds by default). Report failed or delayed checkpoints.
Saves use atomic replacement so a failed save does not corrupt the image. Notice outside edits and compare the
destination's length and SHA-256 before replacing it.

Keep the recovery journal and the per-image lock used by Retrocore writers. One process at a time owns a given
machine's journal, including the language server when it handles off-machine actions. Do not design for shared
journals across PCs, arbitrary writer interleavings on the same local data, hostile local storage, or mismatched
extension and host versions. This does not make disk and tape images trusted input; keep codec validation.

## Identify the action and its owner

Before editing, trace the operation from the UI or DAP request through dispatch to the machine/device and storage layer. Write down:

- The machine/session identity, device, mounted medium, media revision or snapshot, and requested action.
- Whether the operation mutates the mounted medium in place, replaces it, or removes it.
- Which layer owns each side effect: save, machine action, retained-media/Undo registration, journal update, and notification.
- Which actions need confirmation, which can run while stopped, and which intentionally differ across machines.

Do not infer semantics from an action name. PET RECORD writes to the mounted tape in place; BBC cassette RECORD can replace the mounted tape. A replacement guard or Undo path must not silently change the in-place case.

## Preserve the callback and result contract

`MediaActions.Device` uses the machine callback to perform an eject/insert that releases changed media, and only records the outgoing medium for Undo after that machine action succeeds. If the callback is missing, it cannot establish that the action occurred. At the `DebugSession` call site, a `null` result delegates the machine action to the caller; a returned answer means the caller must not issue that same action again. For callback-mediated discard, the answer is returned only after the callback succeeds.

Keep the ordering explicit:

1. Validate the request and target.
2. Obtain any required confirmation for the mount or file revision the action will change.
3. Perform the action through its owner.
4. Only after success, update retained-media/Undo or journal state.
5. Return the truthful outcome and notify the user of failures.

Never report success-shaped fallback data after a failed save, replacement, or recovery. On failure, leave the original medium and usable recovery state intact, and surface the error using the repository's established reporting path.

## Check at the point of action

Send a confirmed action to its originating session and device. Check one mount generation at the operation that
acts on the mount: if the guest swaps disks while an eject prompt is open, the answer must not eject the new disk.
For a save, check the destination revision under the image lock before replace. Do not add independent identity
tokens or repeat the same confirmation check after each `await` or in each queue.

## Test failure and variant boundaries

Add focused tests for the affected path, preferably with deterministic barriers and injected I/O errors rather than sleeps:

- Dirty-media eject/replace, successful save, failed save, failed machine action, and Undo after success.
- A confirmation answered after a mount changes; assert the new mount is untouched. An outside edit made before a save; assert the save reports a conflict.
- Journal recovery when the original source image is missing or unreadable, when that case is within scope.
- Each shared action on one replacement-style and one in-place machine.
- User-visible result, journal/Undo state, and persisted bytes, not just the helper's return value.

For journal changes, check recovery of the last committed checkpoint after a host crash. For save changes, check
that a failed write leaves the previous image intact. No exhaustive crash-point matrix or arbitrary multi-writer
stress tests are required. The per-image lock coordinates Retrocore saves, not an external edit that races the replace.

Use the existing media/DAP test helpers and fixture policy. A test skipped because its disk image is unavailable is not evidence for that scenario. For a larger code change, use `pre-pr-self-review` to record the contract, variants, and validation gaps.
