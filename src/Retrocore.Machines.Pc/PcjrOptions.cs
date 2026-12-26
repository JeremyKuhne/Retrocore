// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What a PCjr has.
/// </summary>
public sealed record PcjrOptions
{
    /// <summary>
    ///  Gets the RAM in kilobytes: 64, or 128 with IBM's 64KB Memory and Display Expansion.
    /// </summary>
    public int RamKilobytes { get; init; } = 128;

    /// <summary>
    ///  Gets whether it has the diskette drive and its adapter, as the more expensive of IBM's two models does.
    /// </summary>
    public bool HasDisketteDrive { get; init; } = true;

    /// <summary>
    ///  Gets whether it has IBM's Parallel Printer Attachment on its side.
    /// </summary>
    public bool HasPrinterAttachment { get; init; }
}
