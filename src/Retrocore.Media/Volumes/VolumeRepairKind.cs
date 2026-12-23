// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What a repair of a volume does.
/// </summary>
public enum VolumeRepairKind
{
    /// <summary>
    ///  Marks the sectors that files have as in use.
    /// </summary>
    MarkUsed,

    /// <summary>
    ///  Marks the sectors that no file has as free.
    /// </summary>
    MarkFree,

    /// <summary>
    ///  Gives a file its own copy of what it shares.
    /// </summary>
    Separate
}
