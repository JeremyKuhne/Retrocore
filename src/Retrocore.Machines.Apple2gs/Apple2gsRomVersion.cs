// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Apple IIgs's ROM revisions, which also name its two logic boards.
/// </summary>
public enum Apple2gsRomVersion
{
    /// <summary>
    ///  ROM 00 (1986): 128 KB, on the 256 KB logic board.
    /// </summary>
    Rom00,

    /// <summary>
    ///  ROM 01 (1987): 128 KB, on the 256 KB logic board.
    /// </summary>
    Rom01,

    /// <summary>
    ///  ROM 03 (1989): 256 KB, on the 1 MB logic board.
    /// </summary>
    Rom03
}