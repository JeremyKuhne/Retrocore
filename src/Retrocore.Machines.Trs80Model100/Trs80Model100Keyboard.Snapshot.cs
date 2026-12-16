// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Keyboard
{
    /// <summary>
    ///  The keyboard's captured state, from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="Columns">A copy of the keys down in each column.</param>
    /// <param name="Typed">The keys still to type, in order.</param>
    /// <param name="Current">The key being typed, if any.</param>
    /// <param name="Remaining">The cycles left in the key's hold or release.</param>
    /// <param name="KeyDown">Whether the typed key itself is down yet.</param>
    /// <param name="Prefix">The GRPH, CODE or NUM typed to be held with the next key.</param>
    internal readonly record struct Snapshot(
        byte[] Columns,
        (Trs80Model100Key Key, Trs80Model100Modifiers Modifiers)[] Typed,
        (Trs80Model100Key Key, Trs80Model100Modifiers Modifiers)? Current,
        int Remaining,
        bool KeyDown,
        Trs80Model100Modifiers Prefix);
}
