// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A computer with an 8088 that <see cref="PcMachine"/> can be.
/// </summary>
public enum PcModel
{
    /// <summary>
    ///  The IBM Personal Computer of 1981.
    /// </summary>
    Ibm5150,

    /// <summary>
    ///  The IBM Personal Computer XT of 1983: 64K of ROM, one block of switches, no cassette port, and room for a fixed
    ///  disk.
    /// </summary>
    Ibm5160
}
