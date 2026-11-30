// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Circular bitstream, quarter-track head and deterministic MC3470 weak-bit window.
/// </summary>
internal sealed partial class DiskIIDrive
{
    private const ulong HalfClock = 1_000_000_000;
    private const ulong ReadBitTime = 125UL * 2_041_000;

    private ulong _fraction;
    private uint _random = 0x6502D15C;
    private int _headWindow;
    private bool _writeFlux;
    private bool _writing;

    /// <summary>
    ///  Gets caller-owned media.
    /// </summary>
    internal WozDisk? Media { get; private set; }

    /// <summary>
    ///  Gets a number that changes each time media goes in or comes out, however it does, and that no other mount in
    ///  the process has had.
    /// </summary>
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
    }
}
