// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    /// <summary>
    ///  Calls the Operating System's utilities, and those that copy and change blocks.
    /// </summary>
    public void UseUtilities()
    {
        if (_hasLargeRom) { UseLargeSettings(); }
        const uint SettingsCopy = 0x1F8;
        System("WriteParam", SettingsCopy, 0xFFFF_FFFF).D0.Should().Be(0);
        System("InitUtil").D0.Should().Be(0);
        uint time = _calls.Words(0, 0);
        System("SetDateTime", d0: 3_000_000_000).D0.Should().Be(0);
        System("ReadDateTime", time).D0.Should().Be(0);
        _calls.LongAt(time).Should().BeInRange(3_000_000_000, 3_000_000_002);
        uint ticks = Long("TickCount");
        System("Delay", 5).D0.Should().BeInRange(ticks + 5, ticks + 8);

        // Strings, as they are, and without their case and marks: bits 9 and 10 of the trap word.
        uint text = _calls.Text("Retrocore"), other = _calls.Text("RETROCORE"), third = _calls.Text("Retrocosm");
        const uint Lengths = 0x0009_0009;
        System("CmpString", text + 1, Lengths, text + 1).D0.Should().Be(0);
        System("CmpString", text + 1, Lengths, other + 1).D0.Should().Be(0, "capitals are the same");
        _calls.Registers(Trap("CmpString") | 0x400, text + 1, Lengths, other + 1).D0.Should().Be(1);
        _calls.Registers(Trap("CmpString") | 0x200, text + 1, Lengths, third + 1).D0.Should().Be(1);
        System("CmpString", text + 1, 0x0009_0008, text + 1).D0.Should().Be(1);
        if (_hasLargeRom) { Compare(text + 1, third + 1); }
        uint mixed = _calls.Bytes(4, (byte)'a', 0x8E, (byte)'z', (byte)'!');
        _calls.Registers(Trap("UprString") | 0x200, mixed + 1, 4);
        Encoding.ASCII.GetString(_calls.BytesAt(mixed + 1, 4)).Should().Be("AEZ!", "the accent is off");

        // A driver put in the table, from a block of the program's.
        uint driver = System("NewHandle", d0: 60).A0;
        System("RDrvrInstall", _calls.LongAt(driver) & 0xFF_FFFF, unchecked((uint)-41));
        System("DrvrRemove", d0: unchecked((uint)-41));

        UseHandles();
    }

    // The 256 bytes of the Plus's clock chip: a call's long has how many bytes, and where they start.
    private void UseLargeSettings()
    {
        uint settings = _calls.Bytes(new byte[256]);
        const int ReadSettings = 0xA051, WriteSettings = 0xA052;
        _calls.Registers(ReadSettings, settings, 0x0100_0000);
        byte[] before = _calls.BytesAt(settings, 256);
        _calls.Registers(WriteSettings, _calls.Bytes(1, 2, 3, 4), 0x0004_0040).D0.Should().Be(0);
        _calls.Registers(ReadSettings, settings, 0x0004_0040).D0.Should().Be(0);
        _calls.BytesAt(settings, 4).Should().Equal(1, 2, 3, 4);
        _calls.Registers(WriteSettings, _calls.Bytes(before.AsSpan(0x40, 4)), 0x0004_0040);
    }

    // Which of two texts of nine letters is first: the first one.
    private void Compare(uint first, uint second)
    {
        const uint Lengths = 0x0009_0009;
        System("RelString", first, Lengths, second).D0.Should().Be(0xFFFF_FFFF);
        System("RelString", second, Lengths, first).D0.Should().Be(1);
        _calls.Registers(Trap("RelString") | 0x600, first, Lengths, first).D0.Should().Be(0);
        System("RelString", first, 0x0008_0009, first).D0.Should().Be(0xFFFF_FFFF);
    }

    private void UseHandles()
    {
        uint text = _calls.Text("one two one");
        (uint block, uint error) = _calls.Registers(Trap("PtrToHand"), text + 1, 11);
        error.Should().Be(0);
        Contents(block).Should().Be("one two one");
        uint two = _calls.Text("two"), wide = _calls.Text("twenty");
        Long("Munger", block, 0u, two + 1, 3u, wide + 1, 6u).Should().Be(10);
        Contents(block).Should().Be("one twenty one");
        Long("Munger", block, 0u, wide + 1, 6u, two + 1, 2u).Should().Be(6);
        Contents(block).Should().Be("one tw one");
        Long("Munger", block, 0u, two + 1, 2u, 0u, 0u).Should().Be(4, "it is only looked for");
        Long("Munger", block, 0u, _calls.Text("xyz") + 1, 3u, two + 1, 3u).Should().Be(0xFFFF_FFFF);
        Long("Munger", block, 4u, 0u, 2u, two + 1, 3u).Should().Be(7);
        Contents(block).Should().Be("one two one");
        Long("Munger", block, 7u, 0u, 0xFFFF_FFFF, two + 1, 0u);
        Contents(block).Should().Be("one two");
        if (_hasLargeRom)
        {
            const int MungeUsedBytes = 0xA819;
            _calls.Long(MungeUsedBytes, 7u, 20u, block, 0u, two + 1, 3u, wide + 1, 6u).Should().Be(10);
        }
        else
        {
            Long("Munger", block, 0u, two + 1, 3u, wide + 1, 6u).Should().Be(10);
        }

        uint copy = System("HandToHand", block).A0;
        copy.Should().NotBe(block);
        Contents(copy)[..10].Should().Be("one twenty");
        System("PtrToXHand", text + 1, 3, copy).D0.Should().Be(0);
        Contents(copy).Should().Be("one");
        System("PtrAndHand", text + 4, 4, copy).D0.Should().Be(0);
        Contents(copy).Should().Be("one two");
        System("HandAndHand", copy, a1: copy).D0.Should().Be(0);
        System("PtrToHand", text, 900_000).D0.Should().Be(Error(-108));
        System("PtrToXHand", text, 900_000, copy).D0.Should().Be(Error(-108));
        System("PtrAndHand", text, 900_000, copy).D0.Should().Be(Error(-108));
        System("DisposHandle", copy);
        System("DisposHandle", block);
    }

    private string Contents(uint handle) => Encoding.ASCII.GetString(
        _calls.BytesAt(_calls.LongAt(handle) & 0xFF_FFFF, (int)System("GetHandleSize", handle).D0));
}
