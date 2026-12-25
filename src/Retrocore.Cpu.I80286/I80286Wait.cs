// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  What the execution unit waits for before it goes on.
/// </summary>
internal enum I80286Wait : byte
{
    /// <summary>
    ///  Only a clock, or nothing.
    /// </summary>
    None,

    /// <summary>
    ///  The bus unit to take the request it holds.
    /// </summary>
    Request,

    /// <summary>
    ///  A read's data.
    /// </summary>
    Data
}
