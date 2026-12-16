// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class WesternDigitalFloppyDiskController
{
    /// <summary>
    ///  Each drive's head cylinder, held in the state rather than in an array.
    /// </summary>
    [InlineArray(DriveCount)]
    internal struct DriveCylinders
    {
        private int _cylinder;
    }
}
