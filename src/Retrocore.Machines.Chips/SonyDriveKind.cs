// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Sony's 3.5-inch drives that Apple's machines have.
/// </summary>
public enum SonyDriveKind
{
    /// <summary>
    ///  The 800K drive, which sets its own speed.
    /// </summary>
    DoubleSided,

    /// <summary>
    ///  The 400K drive, which the computer sets the speed of.
    /// </summary>
    SingleSided,

    /// <summary>
    ///  The SuperDrive (FDHD), an 800K drive that reads and writes MFM disks too.
    /// </summary>
    SuperDrive
}
