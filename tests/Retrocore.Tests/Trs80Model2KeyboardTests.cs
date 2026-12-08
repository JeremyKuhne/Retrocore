// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines;
using Retrocore.Machines.Trs80;

// A key held down or let go at a cycle of the 8021's, and a code latched at one.
using Hold = (long At, int Position, bool Down);
using Latched = (long At, byte Code);

namespace Retrocore.Tests;

/// <summary>
///  The Model II's keyboard against its 8021's ROM, <c>65-1991</c>: the codes its keys send and when it sends them.
/// </summary>
[TestClass]
public class Trs80Model2KeyboardTests
{
    // Counted from the keyboard ROM's instructions, in Z80 T-states (40 to the 8021's 10 µs cycle): reset to the start
    // of the first scan's end ($00AD), a scan with no key changing (the rows from $001A and the end of the scan), what
    // sending a code adds ($00BB-$00C2), the stop bit's end in it ($0124) from the start of the scan's end, the 2 cycles
    // $0167 takes when the ring's tail wraps, as its $FF does at power-on, and aging the list of keys just pressed.
    // Run on an 8021 with its cycles counted, the ROM gives the same (HeldKeysMatchTheKeyboardRom).
    private const int FirstScan = 561 * 40;
    private const int Scan = 377 * 40;
    private const int Send = 294 * 40;
    private const int Latch = 300 * 40;
    private const int Wrap = 2 * 40;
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
    ///  The keyboard sends <c>$FF</c> at the end of its first scan, 561 of its 10 µs cycles after power-on: its ROM never
    ///  sets its ring's tail (<c>$1F</c>), which its reset fills with <c>$FF</c> like the rest of its RAM, so the ring
    ///  reads as holding one code, the <c>$FF</c> at <c>$3F</c>. The code latches 302 cycles later, the tail's step
    ///  from <c>$FF</c> to <c>$38</c> taking 2 cycles more than another's; then the ring is empty.
    /// </summary>
    [TestMethod]
    public void SendsFfAtPowerOn()
    {
        Trs80Model2Keyboard keyboard = new();
        keyboard.IsTyping.Should().BeTrue("the ring's tail is not set");
        TicksUntilReady(keyboard).Should().Be(FirstScan + Latch + Wrap);
        keyboard.Read().Should().Be(0xFF);
        keyboard.IsTyping.Should().BeFalse();
        for (int tick = 0; tick < 10 * Scan; tick++) { keyboard.Tick(); }
        keyboard.Ready.Should().BeFalse("it sends nothing more");
    }

    /// <summary>
    ///  The keyboard sends a typed code at the end of a scan once the program has taken the last, latching it 300
    ///  cycles after the end of the scan starts; a scan with a code takes 294 cycles longer. While the program leaves
    ///  a code in the latch, the next waits.
    /// </summary>
    [TestMethod]
    public void SendsACodeAtTheEndOfAScan()
    {
        Trs80Model2Keyboard keyboard = new();
        TicksUntilReady(keyboard);
        keyboard.Read().Should().Be(0xFF, "the code at power-on");
        keyboard.Type((byte)'A').Should().BeTrue();
        keyboard.Type((byte)'B').Should().BeTrue();
        keyboard.Type((byte)'C').Should().BeTrue();

        // The next scan ends a scan and the $FF's send after the first, and its code latches as long after that as
        // the $FF's did, less the tail's wrap.
        TicksUntilReady(keyboard).Should().Be(Scan + Send);
        keyboard.Read().Should().Be((byte)'A');
        TicksUntilReady(keyboard).Should().Be(Scan + Send);
        keyboard.Read().Should().Be((byte)'B');

        // Leaving a code unread for a while holds the next back past several scans' ends.
        Trs80Model2Keyboard held = new();
        TicksUntilReady(held);
        held.Read();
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
    ///  of <c>$019F</c>: one at the start of each scan's end, and one more after sending. With the <c>$FF</c> sent at
    ///  the first, the 56th call, at the 55th scan's end, ages the list of keys just pressed, 85 cycles before a code
    ///  sent there latches; the 59th, after the 56th scan's send, makes that scan 85 cycles longer.
    /// </summary>
    [TestMethod]
    public void AgesTheKeysJustPressedEveryThirdCall()
    {
        Trs80Model2Keyboard keyboard = new();
        int ticks = TicksUntilReady(keyboard);
        keyboard.Read();

        // Just past the 54th scan's end, none of which has aged; the first took the $FF's send and the tail's wrap.
        int end54 = FirstScan + Scan + Send + Wrap + (52 * Scan);
        for (; ticks < end54 + 1; ticks++) { keyboard.Tick(); }

        keyboard.Type((byte)'A');
        TicksUntilReady(keyboard).Should().Be(Scan - 1 + Aging + Latch, "the 56th call ages first");
        keyboard.Read();

        // Taken at once, B goes at the 56th scan's end (calls 58 and 59). The 55th scan, lengthened by its aging and
        // send, ends Scan + Aging + Send after it began, which was Aging + Latch before A latched; B latches Latch later.
        keyboard.Type((byte)'B');
        keyboard.Type((byte)'C');
        TicksUntilReady(keyboard).Should().Be(Scan + Send);
        keyboard.Read();

        // The 59th call, after B's send, lengthens the 56th scan, so C comes a scan, a send and the aging after B.
        TicksUntilReady(keyboard).Should().Be(Scan + Send + Aging);
    }

    /// <summary>
    ///  A key held down sends its code once; held with REPEAT, it sends it again each time the 8021's timer, started at
    ///  <c>$40</c> as an end of scan finds both down, overflows, 192 counts of 32 cycles, as the next end of scan finds:
    ///  the codes and cycles the ROM gives (<see cref="HeldKeysMatchTheKeyboardRom"/>'s <c>repeat</c>). Letting go of
    ///  the key stops it, though REPEAT is still down.
    /// </summary>
    [TestMethod]
    public void RepeatSendsTheLastCodeAgain()
    {
        Latched[] expected =
        [
            (863, 0xFF), (6357, 0x61), (12420, 0x61), (18833, 0x61), (25202, 0x61), (31656, 0x61), (38110, 0x61)
        ];

        RunModel(s_scripts["repeat"].Holds, 60_000, [.. expected.Select(latched => latched.At)])
            .Should().Equal(expected);

        // Without REPEAT the key sends once.
        Trs80Model2Keyboard keyboard = new();
        TicksUntilReady(keyboard);
        keyboard.Read();
        keyboard.Press(A);
        TicksUntilReady(keyboard);
        keyboard.Read().Should().Be(0x61);
        for (int tick = 0; tick < 100 * Scan; tick++)
        {
            keyboard.Tick();
            keyboard.Ready.Should().BeFalse("the key is held without REPEAT");
        }
    }

    /// <summary>
    ///  REPEAT sends the last code sent, R5, not the key's: held with CTRL after A is let go, the ROM's end of scan adds
    ///  its flags to themselves (<c>ADDC A,R2</c> at <c>$00E1</c>), setting the flag that the last key is down, so
    ///  <c>a</c> repeats with no key down, and again with REPEAT alone, until a key is pressed and let go
    ///  (<see cref="HeldKeysMatchTheKeyboardRom"/>'s <c>repeat with control</c>).
    /// </summary>
    [TestMethod]
    public void RepeatWithControlRepeatsTheLastCode()
    {
        Latched[] expected =
        [
            (863, 0xFF), (3661, 0x61), (24374, 0x61), (30828, 0x61), (37282, 0x61), (52210, 0x61), (58749, 0x61),
            (65203, 0x61), (76499, 0x61)
        ];

        RunModel(s_scripts["repeat with control"].Holds, 110_000, [.. expected.Select(latched => latched.At)])
            .Should().Equal(expected);
    }

    /// <summary>
    ///  A key let go while it is still on the list of the last eight pressed stays down, as the ROM ignores it until
    ///  the list ages it out; a code typed is a key pressed and let go, so it stops REPEAT repeating a key held down.
    /// </summary>
    [TestMethod]
    public void TypingStopsRepeat()
    {
        Trs80Model2Keyboard keyboard = new();
        TicksUntilReady(keyboard);
        keyboard.Read();
        keyboard.Press(Repeat).Should().BeTrue();
        keyboard.Press(A).Should().BeTrue();
        TicksUntilReady(keyboard);
        keyboard.Read().Should().Be(0x61);
        TicksUntilReady(keyboard, scans: 30);
        keyboard.Read().Should().Be(0x61, "REPEAT repeats it");

        keyboard.Type((byte)'z');
        TicksUntilReady(keyboard);
        keyboard.Read().Should().Be((byte)'z');
        for (int tick = 0; tick < 300 * Scan; tick++)
        {
            keyboard.Tick();
            keyboard.Ready.Should().BeFalse("the typed key was the last pressed, and is up");
        }
    }

    /// <summary>
    ///  Keys are found by name, the modifiers among them; there is no key where the ROM's tables have none.
    /// </summary>
    [TestMethod]
    public void FindsKeysByName()
    {
        Trs80Model2Keyboard.Position("REPEAT").Should().Be(Repeat);
        Trs80Model2Keyboard.Position("shift").Should().Be(Shift);
        Trs80Model2Keyboard.Position("Right SHIFT").Should().Be(Trs80Model2Keyboard.RightShiftKey);
        Trs80Model2Keyboard.Position("CAPS").Should().Be(Caps);
        Trs80Model2Keyboard.Position("LOCK").Should().Be(Lock);
        Trs80Model2Keyboard.Position("CTRL").Should().Be(Control);
        Trs80Model2Keyboard.Position("a").Should().Be(A);
        Trs80Model2Keyboard.Position("Keypad ENTER").Should().Be(0x35);
        Trs80Model2Keyboard.Position("`").Should().BeNull();

        Trs80Model2Keyboard keyboard = new();
        keyboard.Press(0x00).Should().BeFalse("no key is at position 0");
        keyboard.Press(0x15).Should().BeFalse("row 2 has no key at bit 5");
        keyboard.Press(0x60).Should().BeFalse("there are 12 rows");
        keyboard.Press(-1).Should().BeFalse();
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

    /// <summary>
    ///  Keys held on the matrix give the codes the keyboard's ROM gives, when it gives them: the ROM is run on an 8021
    ///  with its cycles counted (<see cref="Intel8021Keyboard"/>), the keys held and let go at the same moments, and
    ///  every code latched, and the cycle it latches on, is compared. The scripts tap keys, roll over from one to the
    ///  next, hold one with REPEAT, leave the latch full while REPEAT fills the ring, and hold REPEAT with SHIFT, CAPS
    ///  and CTRL, where the ROM's flags go astray (<c>ADDC A,R2</c> at <c>$00E1</c>). The test is inconclusive
    ///  without MAME's <c>trs80m2</c> set in <c>trs80-roms/mame</c>.
    /// </summary>
    /// <param name="name">The script's name.</param>
    [TestMethod]
    [DynamicData(nameof(HeldKeyScripts))]
    public void HeldKeysMatchTheKeyboardRom(string name)
    {
        byte[] rom = KeyboardRom();
        (Hold[] holds, long until, int readDelay) = s_scripts[name];
        (List<Latched> expected, List<long> reads) = RunRom(rom, holds, until, readDelay);
        List<Latched> actual = RunModel(holds, until, reads);
        int differs = 0;
        while (differs < expected.Count && differs < actual.Count && expected[differs] == actual[differs])
        {
            differs++;
        }

        string first = $"the ROM's {Show(expected, differs)}, here {Show(actual, differs)}";
        actual.Should().Equal(expected, $"{name}: the first of {expected.Count} codes to differ is at {differs}: {first}");
        expected.Should().HaveCountGreaterThan(1, "the script presses keys that send codes");
    }

    /// <summary>
    ///  Gets the names of the scripts <see cref="HeldKeysMatchTheKeyboardRom"/> runs.
    /// </summary>
    public static IEnumerable<object[]> HeldKeyScripts => s_scripts.Keys.Select(name => new object[] { name });

    // Positions on the matrix.
    private const int A = 0x4C;
    private const int B = 0x0B;
    private const int S = 0x2C;
    private const int Two = 0x34;
    private const int Repeat = Trs80Model2Keyboard.RepeatKey;
    private const int Shift = Trs80Model2Keyboard.LeftShiftKey;
    private const int Caps = Trs80Model2Keyboard.CapsKey;
    private const int Lock = Trs80Model2Keyboard.LockKey;
    private const int Control = Trs80Model2Keyboard.ControlKey;

    // Scripts of keys held and let go, at the 8021's cycles; how long they run; and how long the program leaves a
    // code in the latch: 0 for taking it at once, a number of cycles for taking it at the first end of a scan that
    // long after, or less than 0 for taking it exactly that many cycles after, whatever the ROM is doing.
    private static readonly Dictionary<string, (Hold[] Holds, long Until, int ReadDelay)> s_scripts = new()
    {
        ["taps"] = ([Down(1000, A), Up(9000, A), Down(12000, B), Up(18000, B), Down(30000, A), Up(36000, A)], 60_000, 0),
        ["rollover"] = (
            [Down(2000, A), Down(2600, S), Up(3100, A), Down(3500, B), Up(4000, S), Up(4400, B), Down(4800, A),
            Up(5300, A), Down(5700, A), Up(9000, A)], 40_000, 0),
        ["shift and caps"] = (
            [Down(2000, Shift), Down(3000, A), Up(5000, A), Up(6000, Shift), Down(8000, Caps), Up(9000, Caps),
            Down(10000, Two), Up(12000, Two), Down(14000, Control), Down(15000, S), Up(17000, S), Up(18000, Control),
            Down(20000, Lock), Up(21000, Lock), Down(23000, B), Up(25000, B), Down(27000, Shift), Up(28000, Shift),
            Down(30000, B), Up(32000, B)], 50_000, 0),
        ["repeat"] = ([Down(2000, Repeat), Down(5000, A), Up(40000, A), Up(45000, Repeat)], 60_000, 0),
        ["repeat pressed late"] = (
            [Down(2000, A), Down(9000, Repeat), Up(40000, Repeat), Down(50000, Repeat), Up(70000, A),
            Up(80000, Repeat)], 90_000, 0),
        ["repeat after another key"] = (
            [Down(2000, Repeat), Down(5000, A), Down(20000, B), Up(30000, B), Up(40000, A), Up(45000, Repeat)],
            60_000, 0),
        ["repeat with the latch full"] = ([Down(2000, Repeat), Down(5000, A), Up(90000, A), Up(95000, Repeat)], 200_000, 20_000),
        ["repeat with control"] = (
            [Down(2000, A), Up(3000, A), Down(10000, Control), Down(10500, Repeat), Up(40000, Repeat),
            Up(41000, Control), Down(45000, Repeat), Up(70000, Repeat), Down(75000, A), Up(77000, A),
            Down(85000, Repeat), Up(100000, Repeat)], 110_000, 0),
        ["repeat with shift"] = (
            [Down(2000, Repeat), Down(3000, Shift), Up(4000, Shift), Down(6000, A), Up(8000, A), Up(9000, Repeat),
            Down(10000, B), Up(12000, B), Down(14000, Shift), Up(15000, Shift), Down(16000, B), Up(18000, B)],
            30_000, 0),
        ["repeat with caps"] = (
            [Down(2000, Caps), Up(2500, Caps), Down(5000, Repeat), Down(6000, A), Up(8000, A), Up(9000, Repeat),
            Down(12000, A), Up(14000, A)], 30_000, 0),
        ["many keys at once"] = (
            [Down(2000, A), Down(2000, B), Down(2000, S), Down(2000, Two), Down(2000, 0x03), Down(2000, 0x04),
            Down(2000, 0x06), Down(2000, 0x0A), Down(2000, 0x0C), Up(9000, A), Up(9000, B), Up(9000, S),
            Up(9000, Two), Up(9000, 0x03), Up(9000, 0x04), Up(9000, 0x06), Up(9000, 0x0A), Up(9000, 0x0C)],
            60_000, 3000),
        ["keys queued while repeating"] = (
            [Down(2000, Repeat), Down(5000, A), Down(30000, B), Down(30000, S), Down(30000, Two), Down(30000, 0x03),
            Down(30000, 0x04), Down(30000, 0x06), Down(30000, 0x0A), Down(30000, 0x0C), Up(36000, B), Up(36000, S),
            Up(36000, Two), Up(36000, 0x03), Up(36000, 0x04), Up(36000, 0x06), Up(36000, 0x0A), Up(36000, 0x0C),
            Down(90000, 0x0C), Down(90000, 0x0A), Down(90000, 0x06), Up(95000, 0x0C), Up(95000, 0x0A), Up(95000, 0x06),
            Up(250000, A), Up(260000, Repeat)], 300_000, 2500),
        ["keys queued while repeating, taken soon"] = (
            [Down(2000, Repeat), Down(5000, A), Down(30000, B), Down(30000, S), Down(30000, Two), Down(30000, 0x03),
            Down(30000, 0x04), Down(30000, 0x06), Down(30000, 0x0A), Down(30000, 0x0C), Up(36000, B), Up(36000, S),
            Up(36000, Two), Up(36000, 0x03), Up(36000, 0x04), Up(36000, 0x06), Up(36000, 0x0A), Up(36000, 0x0C),
            Up(250000, A), Up(260000, Repeat)], 300_000, -20),
        ["repeat taken at odd moments"] = ([Down(2000, Repeat), Down(5000, A), Up(150000, A), Up(155000, Repeat)], 200_000, -4567),
    };

    private static string Show(List<Latched> latches, int index) =>
        index < latches.Count ? $"${latches[index].Code:X2} at {latches[index].At}" : "nothing";

    private static Hold Down(long at, int position) => (at, position, Down: true);

    private static Hold Up(long at, int position) => (at, position, Down: false);

    // Runs the ROM, reading each code at once, at the first end of a scan a delay after it latched, or exactly a delay
    // after; returns the codes latched and the cycles the reads came at.
    private static (List<Latched> Latches, List<long> Reads) RunRom(byte[] rom, Hold[] holds, long until, int readDelay)
    {
        Intel8021Keyboard keyboard = new(rom);
        List<Latched> latches = [];
        List<long> reads = [];
        long readAfter = -1;
        long readAt = -1;
        int next = 0;
        while (keyboard.Cycles < until)
        {
            while (next < holds.Length && keyboard.Cycles >= holds[next].At)
            {
                keyboard.Hold(holds[next].Position, holds[next].Down);
                next++;
            }

            if (readAfter >= 0 && keyboard.Pc == 0x00AD && keyboard.Cycles >= readAfter)
            {
                keyboard.LatchFull = false;
                reads.Add(keyboard.Cycles);
                readAfter = -1;
            }

            if (readAt >= 0 && keyboard.Cycles >= readAt)
            {
                keyboard.LatchFull = false;
                reads.Add(readAt);
                readAt = -1;
            }

            if (!keyboard.Step()) { continue; }
            latches.Add((keyboard.Cycles, keyboard.Latched));
            if (readDelay == 0)
            {
                keyboard.LatchFull = false;
                reads.Add(keyboard.Cycles);
            }
            else if (readDelay > 0)
            {
                readAfter = keyboard.Cycles + readDelay;
            }
            else
            {
                readAt = keyboard.Cycles - readDelay;
            }
        }

        return (latches, reads);
    }

    // Runs the keyboard with the same keys, reading the latch at the same cycles.
    private static List<Latched> RunModel(Hold[] holds, long until, List<long> reads)
    {
        const int Cycle = 40;
        Trs80Model2Keyboard keyboard = new();
        List<Latched> latches = [];
        int next = 0;
        int read = 0;
        for (long tick = 1; tick <= until * Cycle; tick++)
        {
            // What the ROM sees from an instruction at a cycle on, the keyboard sees from that cycle's first T-state.
            while (next < holds.Length && tick == holds[next].At * Cycle)
            {
                if (holds[next].Down)
                {
                    keyboard.Press(holds[next].Position);
                }
                else
                {
                    keyboard.Release(holds[next].Position);
                }

                next++;
            }

            if (read < reads.Count && tick == reads[read] * Cycle && keyboard.Ready)
            {
                keyboard.Read();
                read++;
            }

            bool ready = keyboard.Ready;
            keyboard.Tick();
            if (keyboard.Ready && !ready)
            {
                latches.Add((tick / Cycle, keyboard.Data));
                if (read < reads.Count && reads[read] * Cycle == tick)
                {
                    keyboard.Read();
                    read++;
                }
            }
        }

        return latches;
    }

    private static byte[] KeyboardRom()
    {
        string set = Path.Join(ExternalTestData.Root, "trs80-roms", "mame", "trs80m2.zip");
        if (!File.Exists(set)) { Assert.Inconclusive($"{set} is missing."); }

        using ZipArchive archive = ZipFile.OpenRead(set);
        ZipArchiveEntry? entry = archive.GetEntry("65-1991.z4");
        if (entry is null) { Assert.Inconclusive($"{set} has no 65-1991.z4."); }
        using Stream stream = entry.Open();
        using MemoryStream bytes = new();
        stream.CopyTo(bytes);
        return bytes.ToArray();
    }

    private static int TicksUntilReady(Trs80Model2Keyboard keyboard, int scans = 10)
    {
        int ticks = 0;
        while (!keyboard.Ready)
        {
            keyboard.Tick();
            ticks++;
            ticks.Should().BeLessThan(scans * Scan, "the keyboard sends within a few scans");
        }

        return ticks;
    }
}
