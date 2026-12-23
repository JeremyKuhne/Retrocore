// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.S100;

namespace Retrocore.Machines.Altair;

/// <summary>
///  The cassette recorder on the 88-ACR: a tape of bytes, as the 88-ACR's modem turns the tones back into the
///  characters the 88-SIO sent.
/// </summary>
/// <remarks>
///  <para>
///   The 88-ACR has no motor control, so a tape moves from the moment it goes in. A tape that plays delivers its
///   next byte to the 88-ACR's receiver every character time, 300 baud, whether or not the program is reading: a
///   byte not read before the next arrives is lost, as on a real recorder, so a program starts reading before the
///   tape plays, or skips a leader. A tape that records takes each byte the 88-ACR sends.
///  </para>
/// </remarks>
public sealed class AltairCassette : S100Cassette
{
    private readonly AltairSio _acr;
    private int _cycles;

    /// <summary>
    ///  Connects the recorder to the 88-ACR.
    /// </summary>
    /// <param name="acr">The 88-ACR's 88-SIO.</param>
    internal AltairCassette(AltairSio acr)
        : base("the 88-ACR, ports $06 and $07")
    {
        _acr = acr;
        _acr.Transmitted = Append;
    }

    /// <summary>
    ///  Advances one CPU cycle: a tape that plays delivers its next byte each character time.
    /// </summary>
    internal void Tick()
    {
        if (!HasNext || ++_cycles < _acr.CyclesPerCharacter) { return; }
        _cycles = 0;
        _acr.Receive(Next());
    }

    /// <inheritdoc/>
    protected override void Loaded() => _cycles = 0;
}
