// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Hosting;

/// <summary>
///  The machine-side facts a history view captures before reading the store.
/// </summary>
/// <param name="Device">The drive's id.</param>
/// <param name="History">The disk's already resolved history, if any.</param>
/// <param name="Medium">The mounted medium, for binding an unresolved history.</param>
/// <param name="Source">The image the medium follows at capture time, if any.</param>
/// <param name="Keeper">The drive's history keeper, if any.</param>
/// <param name="Label">The medium's label for a comparison.</param>
/// <param name="Snapshot">The live disk at capture time, for a comparison against it.</param>
/// <param name="Dirty">Whether the disk differs from its image.</param>
internal sealed record HistoryView(
    string Device,
    Guid? History,
    IMedium Medium,
    DiskSource? Source,
    HistoryKeeper? Keeper,
    string? Label,
    MediumSnapshot? Snapshot,
    bool Dirty);
