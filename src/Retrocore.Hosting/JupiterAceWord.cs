// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A word in the dictionary that a Jupiter Ace's FORTH has in RAM.
/// </summary>
/// <param name="Name">Its name.</param>
/// <param name="Start">The address of its name, where it starts.</param>
/// <param name="Code">The address of its code field, which stands for the word in the lists of others.</param>
/// <param name="End">The address after it.</param>
internal readonly record struct JupiterAceWord(string Name, ushort Start, ushort Code, ushort End)
{
    /// <summary>
    ///  Gets the address of the parameter field: the list of a word that <c>:</c> made, or a variable's number.
    /// </summary>
    internal ushort Parameters => (ushort)(Code + 2);
}
