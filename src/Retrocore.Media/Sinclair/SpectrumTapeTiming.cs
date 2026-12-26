// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Sinclair;

/// <summary>
///  The lengths of a block's pulses, in <see cref="SpectrumTapeSignal.UnitsPerSecond"/>.
/// </summary>
/// <param name="Pilot">Each pulse of the tone before the data.</param>
/// <param name="FirstSync">The first of the two pulses after the tone.</param>
/// <param name="SecondSync">The second.</param>
/// <param name="Zero">Each of a 0 bit's two pulses.</param>
/// <param name="One">Each of a 1 bit's two pulses.</param>
/// <param name="PilotPulses">The pulses of the tone.</param>
public readonly record struct SpectrumTapeTiming(
    ushort Pilot,
    ushort FirstSync,
    ushort SecondSync,
    ushort Zero,
    ushort One,
    ushort PilotPulses);
