// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  How a paragraph's lines are between the margins.
/// </summary>
internal enum DocumentAlignment
{
    /// <summary>
    ///  They start at the left one.
    /// </summary>
    Left,

    /// <summary>
    ///  They are in the middle.
    /// </summary>
    Center,

    /// <summary>
    ///  They end at the right one.
    /// </summary>
    Right,

    /// <summary>
    ///  They go from one to the other.
    /// </summary>
    Justified
}
