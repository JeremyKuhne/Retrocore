// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Circular bitstream, quarter-track head and deterministic MC3470 weak-bit window.
/// </summary>
[Stateful]
internal sealed partial class DiskIIDrive
{
    private const ulong HalfClock = 1_000_000_000;
    private const ulong ReadBitTime = 125UL * 2_041_000;

    // The IWM's clock, 7.16 MHz, in the same units, and the 28 of them in the 4-microsecond cells it writes.
    private const ulong IwmClock = 285_092_064;
    private const int IwmClocksPerCell = 28;

    private ulong _fraction;
    private uint _random = 0x6502D15C;
    private int _headWindow;
    private bool _writeFlux;
    private bool _writing;
    private int _iwmClocks;

    /// <summary>
    ///  Gets caller-owned media.
    /// </summary>
    [NotState("The disk, which the state keeps itself")]
    internal WozDisk? Media { get; private set; }

    /// <summary>
    ///  Gets a number that changes each time media goes in or comes out, however it does, and that no other mount in
    ///  the process has had.
    /// </summary>
    [NotState("The disk, which the state keeps itself")]
    internal int MountGeneration { get; private set; }

    /// <summary>
    ///  Changes media while retaining its angular position across differing track lengths.
    /// </summary>
    /// <param name="media">The new disk, or null for eject.</param>
    internal void SetMedia(WozDisk? media)
    {
        int oldLength = BitCount;
        if (!ReferenceEquals(media, Media) || media is not null)
        {
            MountGeneration = MountGenerations.Next();
        }

        Media = media;
        BitPosition = (int)((long)BitPosition * BitCount / oldLength);
        _headWindow = 0;
        _writeFlux = false;
        _writing = false;
        _iwmClocks = 0;
    }

    /// <summary>
    ///  Gets the radial position.
    /// </summary>
    internal int QuarterTrack { get; private set; }

    /// <summary>
    ///  Gets the current angular bit position.
    /// </summary>
    internal int BitPosition { get; private set; }

    /// <summary>
    ///  Gets or sets the rotor's eight magnetic positions.
    /// </summary>
    internal int Rotor { get; set; }

    /// <summary>
    ///  Gets the current track length; empty space has a stable angular reference.
    /// </summary>
    internal int BitCount => Media?.Track(QuarterTrack)?.BitCount ?? 51024;

    /// <summary>
    ///  Moves the head while retaining angular alignment across unequal track lengths.
    /// </summary>
    /// <param name="delta">Quarter-track motion.</param>
    internal void Step(int delta)
    {
        int oldLength = BitCount;
        QuarterTrack = Math.Clamp(QuarterTrack + delta, 0, 159);
        BitPosition = (int)((long)BitPosition * BitCount / oldLength);
    }

    /// <summary>
    ///  Turns the rotor to the stepper's magnets, and the head with it. One straight across from it does not move it.
    /// </summary>
    /// <param name="magnets">The magnets that are on, phase 0 in bit 0.</param>
    internal void Attract(byte magnets)
    {
        int target = MagnetPosition[magnets];
        if (target < 0) { return; }
        int direction = (target - Rotor + 8) & 7;
        if (direction > 4) { direction -= 8; }
        if (direction == 4) { return; }
        Step(direction);
        Rotor = target;
    }

    private static ReadOnlySpan<sbyte> MagnetPosition => [-1,0,2,1,4,-1,3,-1,6,7,-1,-1,5,-1,-1,-1];

    /// <summary>
    ///  Turns the disk under the head for an IWM, up to the next read pulse.
    /// </summary>
    /// <param name="clocks">The most clocks of 7.16 MHz to turn for.</param>
    /// <param name="pulse">Whether it stopped at a MC3470 read pulse.</param>
    /// <returns>The clocks it turned for.</returns>
    internal int Read(int clocks, out bool pulse)
    {
        ulong interval = (ulong)(Media?.OptimalBitTiming ?? 32) * ReadBitTime;
        int turned = 0;
        pulse = false;
        _iwmClocks = 0;
        while (turned < clocks && !pulse)
        {
            ulong wanted = _fraction >= interval ? 1 : (interval - _fraction + IwmClock - 1) / IwmClock;
            int step = (int)Math.Min(wanted, (ulong)(clocks - turned));
            _fraction += (ulong)step * IwmClock;
            turned += step;
            pulse = _fraction >= interval && AdvanceBits(writing: false, interval);
        }

        return turned;
    }

    /// <summary>
    ///  Turns the disk under the head while an IWM writes. A transition goes in the cell nearest to it, counted from the
    ///  last one, and each cell between them is a 0.
    /// </summary>
    /// <param name="clocks">The clocks of 7.16 MHz to turn for.</param>
    /// <param name="transition">Whether the write line changes at their end.</param>
    /// <param name="isInhibited">Whether the write protection line is up, which leaves the disk as it is.</param>
    internal void Write(int clocks, bool transition, bool isInhibited)
    {
        _iwmClocks += clocks;
        while (_iwmClocks >= IwmClocksPerCell * 3 / 2)
        {
            Record(flux: false, isInhibited);
            _iwmClocks -= IwmClocksPerCell;
        }

        if (!transition) { return; }
        Record(flux: true, isInhibited);
        _iwmClocks = 0;
    }

    private void Record(bool flux, bool isInhibited)
    {
        if (!isInhibited && Media is { IsWriteProtected: false } media)
        {
            media.WriteBit(QuarterTrack, BitPosition, flux);
        }

        BitPosition = (BitPosition + 1) % BitCount;
    }

    /// <summary>
    ///  Advances one half CPU clock and returns a delayed read pulse at a bit-cell boundary.
    /// </summary>
    /// <param name="writing">Whether the controller is writing.</param>
    /// <param name="transition">A write-head level transition during this half clock.</param>
    /// <returns>A MC3470 read pulse.</returns>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal bool Tick(bool writing, bool transition)
    {
        _writeFlux |= writing && transition;
        _writing |= writing;
        // Reading, a cell is the media's bit time, 4 µs or 8.16 sequencer clocks. Writing, the controller shifts a bit
        // out every 8 clocks, so a cell is made exactly 8: at 8.16 two bits would now and then fall in one cell and
        // be lost, where a real drive records them a little closer together.
        ulong interval = (ulong)(Media?.OptimalBitTiming ?? 32) * (writing ? 250_000_000UL : ReadBitTime);
        _fraction += HalfClock;
        return _fraction >= interval && AdvanceBits(writing, interval);
    }

    /// <summary>
    ///  Advances two read half-clocks only if neither reaches a bit-cell boundary.
    /// </summary>
    /// <returns>Whether both clocks were advanced; otherwise no state changes.</returns>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal bool TryAdvanceReadPairWithoutBitCell()
    {
        ulong fraction = _fraction + (2 * HalfClock);
        ulong interval = (ulong)(Media?.OptimalBitTiming ?? 32) * ReadBitTime;
        if (fraction >= interval) { return false; }
        _fraction = fraction;
        return true;
    }

    private bool AdvanceBits(bool writing, ulong interval)
    {
        bool pulse = false;
        while (_fraction >= interval)
        {
            _fraction -= interval;
            DiskTrack? track = Media?.Track(QuarterTrack);
            bool raw = track?.ReadBit(BitPosition) ?? false;
            if (writing && Media is { IsWriteProtected: false } media)
            {
                media.WriteBit(QuarterTrack, BitPosition, _writeFlux);
            }

            _writeFlux = _writing = false;
            BitPosition = (BitPosition + 1) % BitCount;
            _headWindow = ((_headWindow << 1) | (raw ? 1 : 0)) & 15;
            if (_headWindow != 0)
            {
                pulse |= (_headWindow & 2) != 0;
            }
            else
            {
                _random ^= _random << 13;
                _random ^= _random >> 17;
                _random ^= _random << 5;
                pulse |= _random % 10 < 3;
            }
        }

        return pulse;
    }

    /// <summary>
    ///  Completes a partial write cell when write mode ends.
    /// </summary>
    internal void EndWrite()
    {
        if (_writing && Media is { IsWriteProtected: false } media)
        {
            media.WriteBit(QuarterTrack, BitPosition, _writeFlux);
        }

        _writeFlux = _writing = false;
        _iwmClocks = 0;
    }
}
