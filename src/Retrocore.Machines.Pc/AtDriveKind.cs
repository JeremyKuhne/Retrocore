// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A diskette drive of the IBM Personal Computer AT.
/// </summary>
public enum AtDriveKind
{
    /// <summary>
    ///  The High Capacity Diskette Drive: 80 tracks at 360 rpm, for 1.2 MB diskettes and the PC's.
    /// </summary>
    HighCapacity,

    /// <summary>
    ///  The Double Sided Diskette Drive: 40 tracks at 300 rpm, 360 KB.
    /// </summary>
    DoubleSided
}
