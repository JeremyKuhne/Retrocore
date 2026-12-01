// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Lcd
{
    /// <summary>
    ///  The panel's captured state, from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="Drivers">Each column driver's state.</param>
    /// <param name="Blank">Whether the panel is blank.</param>
    internal readonly record struct Snapshot(Lcd44102.Snapshot[] Drivers, bool Blank);
}
