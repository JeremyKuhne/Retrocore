// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;

namespace Retrocore.Tests;

internal sealed partial class ReferenceWesternDigitalFloppyDiskController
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
