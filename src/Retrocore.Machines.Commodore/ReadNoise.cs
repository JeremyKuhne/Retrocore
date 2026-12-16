// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore;

/// <summary>
///  The noise a Commodore GCR drive's read amplifier passes for flux when none comes from the disk, timed in the
///  drive's 16 MHz clocks: shared by the 1541's gate array and the 2040's and 4040's read electronics.
/// </summary>
/// <remarks>
///  <para>
///   The amplifier turns its gain up while no flux comes, until it takes noise for flux: 18 to 20 µs with none brings
///   a change from nowhere, and with the gain up more follow at random, 2 to 25 µs apart, until the disk's flux comes
///   back. GCR never leaves more than two zeros between ones, 12 µs even at zone 0, the slowest, so recorded data never
///   meets the noise. The numbers come from a xorshift generator seeded as the logic resets, so a run repeats.
///  </para>
/// </remarks>
internal struct ReadNoise
{
    // In ticks, how long the noise waits after a flux change from the disk, 18-20 µs, and after one of its own,
    // 2-25 µs: the shortest wait and how many more ticks it can take.
    private const int AfterFlux = 289;
    private const int AfterFluxSpread = 31;
    private const int AfterNoise = 33;
    private const int AfterNoiseSpread = 367;
    private const uint Seed = 0x1234ABCD;

    // Ticks since the last flux change, from the disk or the noise; how many the next noise comes after; the
    // generator's state.
    private long _sinceFlux;
    private long _after;
    private uint _state;

    /// <summary>
    ///  Gets how many ticks from now the next noise comes, if no flux comes first.
    /// </summary>
    public readonly long Remaining => Math.Max(0, _after - _sinceFlux);

    /// <summary>
    ///  Seeds the generator, as the logic resets, and starts the wait from no flux.
    /// </summary>
    public void Reset()
    {
        _state = Seed;
        Restart();
    }

    /// <summary>
    ///  Starts the wait from no flux, as reading begins or resumes.
    /// </summary>
    public void Restart() => Flux(fromDisk: true);

    /// <summary>
    ///  Counts ticks with no flux change.
    /// </summary>
    /// <param name="ticks">16 MHz clocks.</param>
    public void Elapse(int ticks) => _sinceFlux += ticks;

    /// <summary>
    ///  Starts the next wait after a flux change: a longer one after the disk's, a shorter one after the noise's.
    /// </summary>
    /// <param name="fromDisk">Whether the change came from the disk.</param>
    public void Flux(bool fromDisk)
    {
        _sinceFlux = 0;
        _after = fromDisk ? AfterFlux + Next(AfterFluxSpread) : AfterNoise + Next(AfterNoiseSpread);
    }

    // The generator's next number, below a limit.
    private int Next(int limit)
    {
        _state ^= _state << 13;
        _state ^= _state >> 17;
        _state ^= _state << 5;
        return (int)(_state % (uint)limit);
    }
}
