// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  Qualifier and processor-state pins recorded in a W65C816 fixture.
/// </summary>
[Flags]
internal enum W65C816BusPins : byte
{
    /// <summary>
    ///  No listed pin is asserted.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Valid data address.
    /// </summary>
    Vda = 1,

    /// <summary>
    ///  Valid program address.
    /// </summary>
    Vpa = 2,

    /// <summary>
    ///  Vector pull.
    /// </summary>
    Vpb = 4,

    /// <summary>
    ///  Emulation mode is active.
    /// </summary>
    Emulation = 8,

    /// <summary>
    ///  The accumulator is 8 bits wide.
    /// </summary>
    Accumulator8 = 16,

    /// <summary>
    ///  The index registers are 8 bits wide.
    /// </summary>
    Index8 = 32,

    /// <summary>
    ///  The memory lock output is active.
    /// </summary>
    MemoryLock = 64
}
