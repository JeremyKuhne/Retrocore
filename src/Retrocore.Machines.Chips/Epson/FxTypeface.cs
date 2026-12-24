// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A shape of an FX printer's letters.
/// </summary>
internal enum FxTypeface
{
    /// <summary>
    ///  The dots of a single pass.
    /// </summary>
    Draft,

    /// <summary>
    ///  Near letter quality, with serifs.
    /// </summary>
    Roman,

    /// <summary>
    ///  Near letter quality, without serifs.
    /// </summary>
    SansSerif
}
