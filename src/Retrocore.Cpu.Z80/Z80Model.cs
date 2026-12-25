// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Z80;

/// <summary>
///  The processors that run the Z80's instructions.
/// </summary>
public enum Z80Model : byte
{
    /// <summary>
    ///  Zilog's Z80.
    /// </summary>
    Z80,

    /// <summary>
    ///  ASCII's R800 of the MSX turbo R: the Z80's instructions with a clock for each bus access and few beside, and
    ///  two multiplications.
    /// </summary>
    R800
}
