// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An operating system call that an instruction makes, such as an Apple III program's <c>BRK</c> into SOS.
/// </summary>
/// <param name="Set">The system's calls.</param>
/// <param name="Number">The call's number.</param>
internal readonly record struct SystemCall(SystemCallSet Set, int Number)
{
    /// <summary>
    ///  Gets the call's name, or its number when it has none.
    /// </summary>
    public string Name => Set.Names.TryGetValue(Number, out string? name) ? name : Set.Format(Number);

    /// <summary>
    ///  Gets the call's name and number, such as <c>OPEN ($C8)</c>, or its number alone when it has no name.
    /// </summary>
    public string Label => Set.Names.TryGetValue(Number, out string? name) ? $"{name} ({Set.Format(Number)})" : Set.Format(Number);
}
