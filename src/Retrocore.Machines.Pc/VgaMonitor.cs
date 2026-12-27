// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The monitor on a VGA.
/// </summary>
public enum VgaMonitor
{
    /// <summary>
    ///  A color monitor, such as IBM's 8513.
    /// </summary>
    Color,

    /// <summary>
    ///  A monochrome monitor, such as IBM's 8503, which shows only what the adapter puts out for green.
    /// </summary>
    Monochrome
}
