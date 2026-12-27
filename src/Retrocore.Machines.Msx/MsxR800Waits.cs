// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The wait states of the FS-A1ST's R800, which the S1990 and the R800 itself add to its accesses.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>MSX-Datapack</i> volume 3, section 2.5, and the <i>MSX turbo R Technical Handbook</i>, sections
///   1.1.5 and 1.2.1 to 1.2.5. An access waits 3 clocks in an external slot, 2 in the internal ROM, and 1 in the RAM
///   when its 256 bytes aren't those of the RAM's last access. The RAM's refresh takes 280 ns every 31 µs. An access
///   to the V9958 less than 8 µs after the one before waits until then.
///  </para>
///  <para>
///   The documents don't give the rest, so these are choices: an I/O port and an interrupt's acknowledge wait as an
///   external slot does, whatever else is in an internal slot waits as the ROM, and the slot register doesn't wait.
///   The refresh holds the first access after it is due.
///  </para>
/// </remarks>
/// <param name="bus">The memory and I/O.</param>
/// <param name="processor">The R800.</param>
internal sealed class MsxR800Waits(MsxBus bus, Z80Processor<MsxBus> processor)
{
    /// <summary>
    ///  The additional clocks for an external slot or I/O access.
    /// </summary>
    internal const int ExternalWaits = 3;

    /// <summary>
    ///  The additional clocks for an internal access that doesn't reach DRAM.
    /// </summary>
    internal const int RomWaits = 2;

    /// <summary>
    ///  The additional clock for reaching a different 256-byte DRAM page.
    /// </summary>
    internal const int PageBreakWaits = 1;

    // 280 ns every 31 µs, and at least 8 µs, in the R800's clocks.
    private const int RefreshWaits = 2;
    private const ulong RefreshPeriod = 222;
    private const ulong VideoInterval = 58;

    // The clocks the coming access still waits, or -1 before it is known.
    private int _left = -1;

    // The RAM's 256 bytes last reached.
    private int _page = -1;
    private ulong _refreshed;
    private ulong? _video;

    /// <summary>
    ///  Gets whether WAIT holds the R800's next clock, and counts it.
    /// </summary>
    /// <param name="clock">The machine's time, in the R800's clocks.</param>
    /// <returns>Whether it does.</returns>
    internal bool Take(ulong clock)
    {
        if (_left < 0)
        {
            Z80MachineCycle cycle = processor.R800BusAccess(out ushort address);
            if (cycle is Z80MachineCycle.Internal or Z80MachineCycle.R800Halt) { return false; }
            _left = cycle switch
            {
                Z80MachineCycle.R800InputRead or Z80MachineCycle.R800OutputWrite => PortWaits(address, clock),
                Z80MachineCycle.R800Fetch or Z80MachineCycle.R800Read or Z80MachineCycle.R800Write =>
                    bus.WxMemoryWaits(address, ref _page),
                _ => ExternalWaits
            };

            if (clock - _refreshed >= RefreshPeriod)
            {
                // Those due while the Z80 ran are over.
                _refreshed = clock - ((clock - _refreshed) % RefreshPeriod);
                _left += RefreshWaits;
            }
        }

        return _left-- > 0;
    }

    /// <summary>
    ///  Forgets the access that a reset breaks off.
    /// </summary>
    internal void Reset()
    {
        _left = -1;
        _page = -1;
        _video = null;
    }

    private int PortWaits(ushort address, ulong clock)
    {
        if ((address & 0xFC) != 0x98) { return ExternalWaits; }
        ulong start = clock + ExternalWaits;
        if (_video is { } last && start < last + VideoInterval) { start = last + VideoInterval; }
        _video = start;
        return (int)(start - clock);
    }
}
