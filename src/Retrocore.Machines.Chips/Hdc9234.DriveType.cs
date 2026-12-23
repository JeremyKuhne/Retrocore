// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Hdc9234
{
    /// <summary>
    ///  The type of drive a drive select command names in its bits 3-2.
    /// </summary>
    private enum DriveType
    {
        /// <summary>
        ///  A hard disk with the IBM PC/AT's format: 512-byte sectors, with no size byte in their ID fields. A format
        ///  command takes such ID fields; the rest is as for the other hard disk format.
        /// </summary>
        HardDiskAt,

        /// <summary>
        ///  A hard disk with the format the chip calls user defined.
        /// </summary>
        HardDisk,

        /// <summary>
        ///  A floppy drive with an 8-inch drive's data rate, 500 kilobits a second in MFM.
        /// </summary>
        FastFloppy,

        /// <summary>
        ///  A floppy drive with a 5¼-inch drive's data rate, 250 kilobits a second in MFM.
        /// </summary>
        Floppy
    }
}
