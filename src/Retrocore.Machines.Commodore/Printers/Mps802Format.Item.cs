// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Printers;

internal sealed partial class Mps802Format
{
    /// <summary>
    ///  A part of a format.
    /// </summary>
    /// <param name="Kind">What it is.</param>
    /// <param name="Codes">Its characters: for a field, those that describe it.</param>
    private readonly record struct Item(Kind Kind, byte[] Codes);
}
