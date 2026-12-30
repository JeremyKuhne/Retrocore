// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol model. Both models share the Sol-PC board (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978,
///  preface and §I, pp. I-2..3).
/// </summary>
public enum SolModel
{
    /// <summary>
    ///  The Sol-20: five S-100 expansion slots, up to 48 KB of S-100 RAM, and the 85-key keyboard with arithmetic pad.
    /// </summary>
    Sol20,

    /// <summary>
    ///  The Sol-10: no S-100 expansion slots, onboard 1 KB system RAM only, and the 70-key keyboard.
    /// </summary>
    Sol10,
}
