// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What <see cref="CodeMap"/> takes a program's byte for.
/// </summary>
public enum CodeKind : byte
{
    /// <summary>
    ///  Nothing says. It lists as an instruction, as it may be one.
    /// </summary>
    Unsure,

    /// <summary>
    ///  Part of an instruction that the program gets to.
    /// </summary>
    Code,

    /// <summary>
    ///  Data, by what the program does with it or what it holds.
    /// </summary>
    Data
}
