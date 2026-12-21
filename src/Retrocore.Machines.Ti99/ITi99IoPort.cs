// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  What is plugged into the TI-99/4A's I/O port, the side port the Speech Synthesizer and the Peripheral Expansion
///  System take: the 8-bit side's byte cycles, the speech module's select (SBE) and the CRU.
/// </summary>
/// <remarks>
///  <para>
///   The port carries the address bus, D0-D7, MEMEN, DBIN, WE, MBE (predecoded for <c>&gt;4000</c>-<c>&gt;5FFF</c>),
///   SBE, CRUCLK, CRUIN, CRUOUT and AUDIO IN (TI-99/4A Console and Peripheral Expansion System Technical Data, A.2,
///   D.2). The port's lines carry every cycle of the 8-bit side; this model passes it only those of the memory
///   expansion's and the DSR's spaces, <c>&gt;2000</c>-<c>&gt;5FFF</c> and <c>&gt;A000</c>-<c>&gt;FFFF</c> (A.3), since
///   <c>&gt;6000</c>-<c>&gt;7FFF</c> is the cartridge's and is not to be decoded on the port (B.1.2.2). A byte
///   cycle's address is the byte's own: the odd byte's, with A15 set, comes first.
///  </para>
///  <para>
///   The port's READY, which a peripheral holds low to stretch a cycle, adds the clocks it was held to the
///   instruction's (<see cref="TakeReadyClocks"/>), as a wait can last far longer than a bus response carries. The
///   port's peripherals run on the processor's clocks (<see cref="Advance"/>).
///  </para>
/// </remarks>
public interface ITi99IoPort
{
    /// <summary>
    ///  Reads one byte cycle of the memory expansion's or the DSR's space.
    /// </summary>
    /// <param name="address">The byte's address.</param>
    /// <returns>The byte driven onto D0-D7, or <see langword="null"/> when nothing drives it.</returns>
    byte? ReadMemory(ushort address);

    /// <summary>
    ///  Reads a byte of the memory expansion's or the DSR's space without a bus cycle, with no effect, for a debugger.
    /// </summary>
    /// <param name="address">The byte's address.</param>
    /// <returns>
    ///  The byte a read would give, or <see langword="null"/> when nothing drives it or it can't be known.
    /// </returns>
    byte? PeekMemory(ushort address);

    /// <summary>
    ///  Writes one byte cycle of the memory expansion's or the DSR's space.
    /// </summary>
    /// <param name="address">The byte's address.</param>
    /// <param name="value">The byte on D0-D7.</param>
    void WriteMemory(ushort address, byte value);

    /// <summary>
    ///  Reads the speech module with SBE active: a read in <c>&gt;9000</c>-<c>&gt;93FF</c>.
    /// </summary>
    /// <returns>The byte driven onto D0-D7, or <see langword="null"/> when nothing drives it.</returns>
    byte? ReadSpeech();

    /// <summary>
    ///  Writes the speech module with SBE active: a write in <c>&gt;9000</c>-<c>&gt;97FF</c>.
    /// </summary>
    /// <param name="value">The byte on D0-D7.</param>
    void WriteSpeech(byte value);

    /// <summary>
    ///  Samples CRUIN for a bit the console's TMS 9901 does not answer.
    /// </summary>
    /// <param name="bitAddress">The bit address on A3-A14, 0 to 4,095.</param>
    /// <returns>The bit, or <see langword="null"/> when nothing drives CRUIN.</returns>
    bool? ReadCru(ushort bitAddress);

    /// <summary>
    ///  Puts a bit on CRUOUT and pulses CRUCLK; the port sees every CRU write, the 9901's included.
    /// </summary>
    /// <param name="bitAddress">The bit address on A3-A14, 0 to 4,095.</param>
    /// <param name="value">The bit.</param>
    void WriteCru(ushort bitAddress, bool value);

    /// <summary>
    ///  Runs the port's peripherals for processor clocks that have passed.
    /// </summary>
    /// <param name="clocks">The processor clocks, wait states included.</param>
    void Advance(long clocks);

    /// <summary>
    ///  Takes the processor clocks the port has held READY low in its cycles since the last call, which the
    ///  instruction adds to its clocks.
    /// </summary>
    /// <returns>The clocks, 0 when READY stayed high.</returns>
    long TakeReadyClocks();

    /// <summary>
    ///  Gets the level on the port's audio input, which the console mixes with its own sound: -1 to 1, 0 for silence
    ///  (Technical Data, A.2).
    /// </summary>
    float Audio { get; }

    /// <summary>
    ///  Gets whether a peripheral holds the port's EXTINT low, the 9901's INT1: the box's INTA, the one interrupt line
    ///  the 99/4A takes (Peripheral Expansion System Theory of Operation, §3.3), which any card may pull low.
    /// </summary>
    bool Interrupt { get; }
}
