// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Imsai;

/// <summary>
///  What backs an address of the IMSAI 8080.
/// </summary>
public enum ImsaiMemoryArea
{
    /// <summary>
    ///  Nothing: it reads $FF.
    /// </summary>
    None,

    /// <summary>
    ///  RAM.
    /// </summary>
    Ram
}
