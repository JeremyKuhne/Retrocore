// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Tests of <see cref="SmartPortBus"/>'s handshake where Apple's firmware doesn't go without a reset or damage.
/// </summary>
[TestClass]
public class SmartPortBusTests
{
    private const int BitClocks = 28;
    private const byte Status = 0, ReadBlock = 1, Init = 5;

    // A packet without contents: seven bytes of header, two of checksum and the end.
    private const int NoContents = 10;

    private static SmartPortBus Bus()
    {
        UniDisk35Drive drive = new(drive: 1, () => 0);
        drive.Insert(Disk35Disk.Blank(Disk35Format.Gcr800), "test", "PO");
        SmartPortBus bus = new([drive]);
        bus.Acknowledge.Should().BeTrue();
        Send(bus, [Init, 1, 0, 0, 0, 0, 0, 0, 0]);
        bus.Acknowledge.Should().BeFalse();
        Receive(bus).Should().Be(NoContents);
        return bus;
    }

    /// <summary>
    ///  A command that comes where the computer could read the answer to the one before, as after a reset, is taken.
    /// </summary>
    [TestMethod]
    public void ACommandTakesAnAnswersPlace()
    {
        SmartPortBus bus = Bus();
        Send(bus, [ReadBlock, 3, 0, 0, 0, 0, 0, 0, 0]);
        bus.SetRequest(request: false);
        while (!bus.Acknowledge) { bus.Wait(1000); }

        Send(bus, [Status, 3, 0, 0, 0, 0, 0, 0, 0]);
        bus.Acknowledge.Should().BeFalse();
        Receive(bus).Should().Be(NoContents + 5);
    }

    /// <summary>
    ///  A damaged command leaves ACK high, and is taken when it comes again.
    /// </summary>
    [TestMethod]
    public void ADamagedCommandIsSentAgain()
    {
        SmartPortBus bus = Bus();
        Send(bus, [Status, 3, 0, 0, 0, 0, 0, 0, 0], damage: 1);
        bus.Acknowledge.Should().BeTrue();
        bus.SetRequest(request: false);
        Send(bus, [Status, 3, 0, 0, 0, 0, 0, 0, 0]);
        bus.Acknowledge.Should().BeFalse();
        Receive(bus).Should().Be(NoContents + 5);
    }

    // Raises REQ and sends a command of nine bytes to unit 1.
    private static void Send(SmartPortBus bus, byte[] contents, byte damage = 0)
    {
        byte checksum = damage;
        byte[] header = [0x81, 0x80, 0x80, 0x80, 0x80, 0x82, 0x81];
        foreach (byte value in (byte[])[.. header, .. contents]) { checksum ^= value; }
        byte[] ones = [.. contents.Select(value => (byte)(value | 0x80))];
        byte[] packet =
        [
            0xFF, 0xC3, .. header, 0x80, .. ones[..2], 0x80, .. ones[2..], (byte)(checksum | 0xAA), (byte)((checksum >> 1) | 0xAA), 0xC8
        ];

        bus.SetRequest(request: true);
        foreach (byte value in packet)
        {
            for (int bit = 0x80; bit != 0; bit >>= 1) { bus.Write(BitClocks, (value & bit) != 0); }
        }

        // The last zeros show as time without an edge.
        bus.Write(2 * BitClocks, transition: false);
    }

    // Takes the answer to a command that was sent, and counts the bytes after $C3.
    private static int Receive(SmartPortBus bus)
    {
        bus.SetRequest(request: false);
        while (!bus.Acknowledge) { bus.Wait(1000); }
        bus.SetRequest(request: true);
        List<byte> bytes = [];
        int shift = 0;
        while (bus.Acknowledge)
        {
            int left = BitClocks;
            bool pulse = false;
            while (left > 0 && !pulse && bus.Acknowledge) { left -= bus.Read(left, out pulse); }
            shift = (shift << 1) | (pulse ? 1 : 0);
            if ((shift & 0x80) == 0) { continue; }
            bytes.Add((byte)shift);
            shift = 0;
        }

        bus.SetRequest(request: false);
        return bytes.Count - 1 - bytes.IndexOf(0xC3);
    }
}
