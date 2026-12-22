// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  The kind of an A2R capture.
/// </summary>
public enum A2rCaptureType
{
    /// <summary>
    ///  A capture of about 1¼ revolutions; version 2's start at the index.
    /// </summary>
    Timing = 1,

    /// <summary>
    ///  A longer capture, about 2¼ revolutions or more.
    /// </summary>
    ExtendedTiming = 3,

    /// <summary>
    ///  Version 3's solved track: one revolution that loops on itself.
    /// </summary>
    Solved = 0x100,
}