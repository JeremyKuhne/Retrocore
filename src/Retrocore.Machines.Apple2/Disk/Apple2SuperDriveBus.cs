// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The memory map of the <see cref="Apple2SuperDriveCard"/>'s own processor.
/// </summary>
/// <remarks>
///  <para>
///   RAM is at $0000-$7FFF and the EPROM at $8000-$FFFF. In the page at $0A00, A7 and A6 choose the SWIM, the head
///   select line or the light, and A0 sets the line or puts the light out. The firmware's <c>SelfTest::Idle</c>,
///   which reads all of memory but $0A00-$0A3F to leave the SWIM alone, agrees that A5 and A4 do not count. An
///   access there does not reach the RAM below, which the host still sees; a read of anything but the SWIM gives the
///   RAM's byte, which the firmware never uses.
///  </para>
///  <para>
///   Apple's firmware uses only $0A40 and $0A41 for the line, and $0A80 and $0A81 for the light; that a read works
///   them as a write does is as MAME's a2superdrive.cpp has it. That they, and the SWIM's sixteen addresses, repeat
///   through each quarter of the page is an assumption.
///  </para>
/// </remarks>
public sealed class Apple2SuperDriveBus : IBus<ushort, byte>
{
    /// <summary>
    ///  The page with the SWIM, the head select line and the light.
    /// </summary>
    internal const int IOPage = 0x0A;

    private readonly Apple2SuperDriveCard _card;

    /// <summary>
    ///  Creates the map.
    /// </summary>
    /// <param name="card">The card whose memory and chips it reaches.</param>
    internal Apple2SuperDriveBus(Apple2SuperDriveCard card) => _card = card;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (address >> 8 != IOPage) { return Peek(address); }
        if ((address & 0xC0) == 0) { return _card.Swim.Read(address & 0x0F, _card.Clock); }
        Switch(address);
        return Peek(address);
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address >= 0x8000) { return; }
        if (address >> 8 != IOPage) { _card.WriteRam(address, value); }
        else if ((address & 0xC0) == 0) { _card.Swim.Write(address & 0x0F, value, _card.Clock); }
        else { Switch(address); }
    }

    /// <summary>
    ///  Reads memory without side effects: the RAM under the I/O page rather than the SWIM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address) => address < 0x8000 ? _card.Ram[address] : _card.Rom[address - 0x8000];

    private void Switch(ushort address)
    {
        bool isOdd = (address & 1) != 0;
        switch (address & 0xC0)
        {
            case 0x40:
                _card.HeadSelect = isOdd;
                break;
            case 0x80:
                _card.IsLit = !isOdd;
                break;
        }
    }
}
