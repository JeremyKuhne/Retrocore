// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  A Macintosh model: what differs between the machines that share the classic logic board.
/// </summary>
/// <param name="Id">The machine's id.</param>
/// <param name="Name">Its name.</param>
/// <param name="RamSize">The size of its memory, in bytes.</param>
/// <param name="RomSize">The size of its ROM, in bytes.</param>
public sealed record MacModel(string Id, string Name, int RamSize, int RomSize)
{
    /// <summary>
    ///  Gets the original Macintosh of 1984, which became the Macintosh 128K.
    /// </summary>
    public static MacModel Mac128K { get; } = new("mac128k", "Macintosh 128K", 0x2_0000, 0x1_0000);

    /// <summary>
    ///  Gets the Macintosh 512K, the same board with larger memory chips.
    /// </summary>
    public static MacModel Mac512K { get; } = new("mac512k", "Macintosh 512K", 0x8_0000, 0x1_0000);
}
