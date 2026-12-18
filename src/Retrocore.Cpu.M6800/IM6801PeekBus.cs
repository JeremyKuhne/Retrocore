// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  A 6801's external bus that a debugger can read without side effects.
/// </summary>
public interface IM6801PeekBus
{
    /// <summary>
    ///  Reads a byte as the 6801 would, without the read's side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte Peek(ushort address);
}
