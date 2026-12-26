// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  Immutable hardware-derived properties published atomically by <see cref="MachineHost"/> so UI reads need no gate.
/// </summary>
/// <param name="Name">The machine's display name.</param>
/// <param name="Model">The machine's model name, or null.</param>
/// <param name="MouseSlot">The Apple II mouse card slot, or 0 without one.</param>
/// <param name="SteppingMouseButtons">
///  The stepping mouse button count (3 for the Alto, 2 for the Atari ST, the IBM PC, the Tandy 1000 and the 1351, 1 for the
///  others', or 0).
/// </param>
/// <param name="LightPen">Whether the machine has a light pen for the pointer to be.</param>
/// <param name="KoalaPad">Whether a KoalaPad is connected, whose stylus the pointer is.</param>
/// <param name="SoundModes">The sound modes the machine offers.</param>
/// <param name="Screens">The monitors the machine's video can be shown on.</param>
/// <param name="HasTape">Whether the machine has a tape drive.</param>
/// <param name="HasDisk">Whether the machine has a disk or block drive.</param>
/// <param name="HasPrintOrSerial">Whether a printer or serial sender can use fast pacing.</param>
internal sealed record MachineHardwareCache(
    string Name,
    string? Model,
    int MouseSlot,
    int SteppingMouseButtons,
    bool LightPen,
    bool KoalaPad,
    IReadOnlyList<string> SoundModes,
    IReadOnlyList<string> Screens,
    bool HasTape = false,
    bool HasDisk = false,
    bool HasPrintOrSerial = false);