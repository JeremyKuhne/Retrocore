// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  How the recovery journal keeps a changed disk or tape in a running machine, as its drive's row says it: the
///  debug protocol's <c>media.recovery</c>.
/// </summary>
/// <param name="LastCheckpoint">When the journal last kept it, in UTC; null when it holds none of it yet.</param>
/// <param name="Behind">
///  Whether the journal does not hold its changes while commits fail or are two intervals late, so a crash would lose
///  them.
/// </param>
/// <param name="MidWrite">Whether the snapshot kept was caught while its drive was writing.</param>
/// <param name="Problem">Why the last commit failed, while it is behind for that; or null.</param>
internal sealed record MediumRecovery(DateTime? LastCheckpoint, bool Behind, bool MidWrite, string? Problem);
