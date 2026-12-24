// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Okidata's printers that <see cref="Microline82Printer"/> is.
/// </summary>
public enum MicrolineModel
{
    /// <summary>
    ///  The Microline 82A, with 80 characters on a line at 10 to the inch.
    /// </summary>
    Ml82A,

    /// <summary>
    ///  The Microline 83A, for wide paper, with 136.
    /// </summary>
    Ml83A
}
