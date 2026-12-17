// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  How a blank medium is made ready in its drive.
/// </summary>
public enum BlankCreation
{
    /// <summary>
    ///  Write the image and insert it, ready for the machine to use.
    /// </summary>
    Insert,

    /// <summary>
    ///  Start the machine's RECORD action to create the file and record onto it.
    /// </summary>
    Record
}
