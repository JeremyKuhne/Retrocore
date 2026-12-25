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
    private const int ExternalWaits = 3;
    private const int RomWaits = 2;
    private const int PageBreakWaits = 1;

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
            Z80BusPhase phase = processor.NextPhase;
            if (phase == Z80BusPhase.Idle) { return false; }
            _left = phase == Z80BusPhase.Port ? PortWaits(clock) : MemoryWaits();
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

    private int PortWaits(ulong clock)
    {
        if ((processor.NextAddress & 0xFC) != 0x98) { return ExternalWaits; }
        ulong start = clock + ExternalWaits;
        if (_video is { } last && start < last + VideoInterval) { start = last + VideoInterval; }
        _video = start;
        return (int)(start - clock);
    }

    private int MemoryWaits()
    {
        // An interrupt's acknowledge is no access to memory.
        if (processor.AccessSamplingWait == Z80MemoryAccess.None) { return ExternalWaits; }
        ushort address = processor.NextAddress;
        if (bus.SlotAt(address) is 1 or 2) { return ExternalWaits; }
        MsxMemoryArea area = bus.AreaAt(address);
        if (area == MsxMemoryArea.SlotRegister) { return 0; }
        if (bus.RamSource(address, area) is not { } index) { return RomWaits; }
        int page = index >> 8;
        if (page == _page) { return 0; }
        _page = page;
        return PageBreakWaits;
    }
}
