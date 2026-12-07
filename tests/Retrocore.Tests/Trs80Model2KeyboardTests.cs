// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The Model II's keyboard against its 8021's ROM, <c>65-1991</c>: the codes its keys send and when it sends them.
/// </summary>
[TestClass]
public class Trs80Model2KeyboardTests
{
    // Counted from the keyboard ROM's instructions, in Z80 T-states (40 to the 8021's 10 µs cycle): reset to the end
    // of the first scan ($0000-$0020), a scan with no key changing (the rows from $001A and the end of the scan at
    // $00AD), what sending a code adds ($00BB-$00C2), and the stop bit's end in it ($0124). A cycle-counting run of
    // the ROM, injecting codes into its queue, gave the same scans.
    private const int FirstScan = 559 * 40;
    private const int Scan = 377 * 40;
    private const int Send = 294 * 40;
    private const int Latch = 302 * 40;
    private const int Aging = 85 * 40;

    /// <summary>
    ///  Every code from <c>$00</c> to <c>$7F</c> has a key but <c>`</c>, which no table of the keyboard ROM holds; CTRL
    ///  gives <c>|</c>, <c>\</c>, <c>~</c> and DEL, and CAPS and CTRL codes with bit 7 set, but not every such code.
    ///  The machine types those it has a key for and leaves out the others.
    /// </summary>
    [TestMethod]
    public void TypesOnlyCodesAKeySends()
    {
        for (int code = 0; code < 0x80; code++)
        {
            Trs80Model2Keyboard.Sends((byte)code).Should().Be(code != 0x60, $"${code:X2}");
        }

        IKeyboard keyboard = Trs80Model2RomTests.Create();
        keyboard.MaximumCode.Should().Be(0xFF);
        keyboard.Type('`').Should().BeFalse();
        keyboard.Type('|').Should().BeTrue("CTRL and 0");
        keyboard.Type(0x7F).Should().BeTrue("CTRL and -");
        keyboard.Type(0xD6).Should().BeTrue("V with CAPS on");
        keyboard.Type(0xB0).Should().BeTrue("0 with CAPS on");
        keyboard.Type(0xA8).Should().BeFalse("CTRL and 9 send \\, not ( with bit 7");
        keyboard.Type(0x80).Should().BeFalse();
        keyboard.Type(0xE0).Should().BeFalse();
        keyboard.Type(0x100).Should().BeFalse();
    }

    /// <summary>
    ///  The keyboard sends a code at the end of its first scan, 559 of its 10 µs cycles after reset, latching it 302
    ///  cycles later; it sends the next at the first scan's end after the program takes it, a scan with a code taking 294
    ///  cycles longer. While the program leaves a code in the latch, the next waits.
    /// </summary>
    [TestMethod]
    public void SendsACodeAtTheEndOfAScan()
    {
        Trs80Model2Keyboard keyboard = new();
        keyboard.Type((byte)'A').Should().BeTrue();
        keyboard.Type((byte)'B').Should().BeTrue();
        keyboard.Type((byte)'C').Should().BeTrue();

        TicksUntilReady(keyboard).Should().Be(FirstScan + Latch);
        keyboard.Read().Should().Be((byte)'A');

        // The next scan ends a scan and a send after the first, and its code latches as long after that as A's did:
        // a scan and a send after A's.
        TicksUntilReady(keyboard).Should().Be(Scan + Send);
        keyboard.Read().Should().Be((byte)'B');

        // Leaving A's code unread for a while holds B back past several scans' ends.
        Trs80Model2Keyboard held = new();
        held.Type((byte)'A');
        held.Type((byte)'B');
        TicksUntilReady(held);
        for (int tick = 0; tick < 10 * Scan; tick++) { held.Tick(); }
        held.Ready.Should().BeTrue();
        held.Read().Should().Be((byte)'A');
        held.IsTyping.Should().BeTrue();
        TicksUntilReady(held).Should().BeInRange(Latch, Scan + Send + Latch);
        held.Read().Should().Be((byte)'B');
        held.IsTyping.Should().BeFalse();
    }

    /// <summary>
    ///  The ROM sets its aging count (<c>$1D</c>) to <c>$38</c> at reset and to 3 when it runs out, counting each call
    ///  of <c>$019F</c>: one at the start of each scan's end, and one more after sending. The 56th call, at the 56th
    ///  scan's end, ages the list of keys just pressed, 85 cycles before a code sent there latches; the 59th, after the
    ///  57th scan's send, makes that scan 85 cycles longer.
    /// </summary>
    [TestMethod]
    public void AgesTheKeysJustPressedEveryThirdCall()
    {
        Trs80Model2Keyboard keyboard = new();

        // Just past the 55th scan's end, none of which has aged.
        int ticks = FirstScan + (54 * Scan) + 1;
        for (int tick = 0; tick < ticks; tick++) { keyboard.Tick(); }

        keyboard.Type((byte)'A');
        TicksUntilReady(keyboard).Should().Be(Scan - 1 + Aging + Latch, "the 56th call ages first");
        keyboard.Read();

        // Taken at once, B goes at the 57th scan's end (calls 57 and 58). The 56th scan, lengthened by its aging and
        // send, ends Scan + Aging + Send after it began, which was Aging + Latch before A latched; B latches Latch later.
        keyboard.Type((byte)'B');
        keyboard.Type((byte)'C');
        TicksUntilReady(keyboard).Should().Be(Scan + Send);
        keyboard.Read();

        // The 59th call, after B's send, lengthens the 57th scan, so C comes a scan, a send and the aging after B.
        TicksUntilReady(keyboard).Should().Be(Scan + Send + Aging);
    }

    /// <summary>
    ///  The keys' codes are the keyboard ROM's: its tables at <c>$200</c>, <c>$280</c>, <c>$300</c> and <c>$380</c>
    ///  hold each key's code alone, with CAPS, with shift and with CTRL, and nothing where there is no key. The test
    ///  is inconclusive without MAME's <c>trs80m2</c> set in <c>trs80-roms/mame</c>.
    /// </summary>
    [TestMethod]
    public void KeysMatchTheKeyboardRom()
    {
        string set = Path.Join(ExternalTestData.Root, "trs80-roms", "mame", "trs80m2.zip");
        if (!File.Exists(set)) { Assert.Inconclusive($"{set} is missing."); }

        byte[] rom;
        using (ZipArchive archive = ZipFile.OpenRead(set))
        {
            ZipArchiveEntry? entry = archive.GetEntry("65-1991.z4");
            if (entry is null) { Assert.Inconclusive($"{set} has no 65-1991.z4."); }
            using Stream stream = entry.Open();
            using MemoryStream bytes = new();
            stream.CopyTo(bytes);
            rom = bytes.ToArray();
        }

        rom.Should().HaveCount(0x400);
        Trs80Model2Key?[] keys = new Trs80Model2Key?[0x80];
        foreach (Trs80Model2Key key in Trs80Model2Keyboard.Keys) { keys[key.Position] = key; }

        for (int position = 0; position < 0x80; position++)
        {
            // Row 2 is the modifiers, which have no codes; the normal and shift tables' first two bytes there are
            // the code that reads them (MOVP A,@A and RET).
            if (position >> 3 == 2)
            {
                keys[position].Should().BeNull();
                continue;
            }

            byte[] codes = [rom[0x200 + position], rom[0x280 + position], rom[0x300 + position], rom[0x380 + position]];
            if (keys[position] is not Trs80Model2Key found)
            {
                codes.Should().AllBeEquivalentTo((byte)0, $"position ${position:X2} has no key");
                continue;
            }

            byte[] expected = [found.Normal, found.Caps, found.Shift, found.Control];
            codes.Should().Equal(expected, $"{found.Name} at ${position:X2}");
        }
    }

    private static int TicksUntilReady(Trs80Model2Keyboard keyboard)
    {
        int ticks = 0;
        while (!keyboard.Ready)
        {
            keyboard.Tick();
            ticks++;
            ticks.Should().BeLessThan(10 * Scan, "the keyboard sends within a few scans");
        }

        return ticks;
    }
}
