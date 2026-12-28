// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  IBM's Monochrome Display and Printer Adapter: its attributes, its picture, its waits and its printer port.
/// </summary>
[TestClass]
public class MdaTests
{
    // The manual's table for the 6845.
    private static readonly byte[] s_crtc =
        [0x61, 0x50, 0x52, 0x0F, 0x19, 0x06, 0x19, 0x19, 0x02, 0x0D, 0x0B, 0x0C, 0, 0, 0x07, 0xD0];

    private const uint Dark = 0x000000;
    private const uint Normal = 0x00AA00;
    private const uint Bright = 0x00FF00;

    /// <summary>
    ///  Matches the eager card at dfdc90e6f, with READY and IRQ 7 sampled every clock but the beam sampled unevenly.
    /// </summary>
    [TestMethod]
    public void ClockTrace()
    {
        Random random = new(0x3B0);
        byte[] font = new byte[PcRoms.CharacterSize];
        random.NextBytes(font);
        Mda video = new(font);
        random.NextBytes(video.Memory);
        byte[] frame = new byte[video.Width * video.Height * 4];
        ulong trace = 0;
        Sample(video.Width);
        Sample(video.Height);
        Sample(video.CyclesPerFrame);
        for (int index = 0; index < s_crtc.Length; index++) { Register(index, s_crtc[index]); }
        Register(0x0E, 0);
        video.WritePort(0x3B8, 0x29);
        for (int field = 0; field < 36; field++)
        {
            Advance(video.CyclesPerFrame - 261 + random.Next(17));
            Sample(video.ReadPort(0x3BA));
            Sample(video.Crtc.Fields);
            Advance(random.Next(133));
            uint address = Mda.MemoryAddress + (uint)random.Next(0x8000);
            video.SelectMemory(address, value: null);
            Advance(2);
            video.WritePort(0x3B8, 0x28);
            Advance(37);
            Sample(video.ReadPort(0x3BA));
            video.WritePort(0x3B8, (byte)(field % 3 == 0 ? 0x09 : 0x29));
            Advance(11);
            Sample(video.SelectPort(0x3B6) ? 1 : 0);
            Advance(7);
            Register(0x0F, field);
            Register(3, 10 + field % 6);
            video.WriteMemory(address, (byte)field);
            Sample(video.PeekMemory(address));
            Advance(19);
            random.NextBytes(video.Memory.AsSpan(0, 256));

            video.WritePort(0x3BC, (byte)('A' + field % 26));
            video.WritePort(0x3BE, 0x1D);
            Advance(field % 17);
            Sample(video.ReadPort(0x3BD));
            video.WritePort(0x3BE, 0x1C);
            Advance(79);
            Sample(video.ReadPort(0x3BD));
            Picture(scanned: true);
            if (field % 7 == 0) { Picture(scanned: false); }
        }

        video.SelectMemory(Mda.MemoryAddress, value: null);
        Advance(2);
        video.Reset();
        Sample(video.ReadPort(0x3BA));
        Sample(video.ReadPort(0x3BE));
        video.WritePort(0x3B8, 0x01);
        Advance(5221);
        Picture(scanned: true);
        Assert.AreEqual("1DBDA940BA5DBB42", trace.ToString("X16"));

        void Register(int index, int value)
        {
            video.WritePort(0x3B4, (byte)index);
            video.WritePort(0x3B5, (byte)value);
        }

        void Advance(int clocks)
        {
            for (int clock = 0; clock < clocks; clock++)
            {
                video.Clock();
                Sample(video.InterruptRequests | (video.IsReady ? 1 : 0));
            }
        }

        void Picture(bool scanned)
        {
            video.Render(frame, scanned);
            foreach (byte value in frame) { Sample(value); }
        }

        void Sample(int value) => trace = (trace * 1_099_511_628_211) ^ (uint)value;
    }

    /// <summary>
    ///  Matches the original per-dot renderer's scanned picture, whole picture and clock trace.
    /// </summary>
    [TestMethod]
    public void RandomizedFramesMatchTheOriginalRenderer()
    {
        Random random = new(0x5151);
        byte[] font = new byte[PcRoms.CharacterSize];
        random.NextBytes(font);
        Mda video = new(font);
        random.NextBytes(video.Memory);
        ulong trace = 0;
        byte[] frame = new byte[video.Width * video.Height * 4];
        for (int register = 0; register < s_crtc.Length; register++) { WriteRegister(register, s_crtc[register]); }

        video.WritePort(0x3B8, 0x29);
        for (int field = 0; field < 35; field++)
        {
            Run(video.CyclesPerFrame / 3);
            WriteRegister(0x0A, random.Next(0x20));
            WriteRegister(0x0B, random.Next(0x20));
            WriteRegister(0x0C, random.Next(8));
            WriteRegister(0x0D, random.Next(256));
            WriteRegister(0x0E, random.Next(8));
            WriteRegister(0x0F, random.Next(256));
            WriteRegister(1, random.Next(70, 84));
            WriteRegister(2, random.Next(78, 88));
            random.NextBytes(video.Memory.AsSpan(random.Next(Mda.MemorySize - 256), 256));

            video.WritePort(0x3B8, (byte)(random.Next(8) << 3));
            Run(random.Next(1, 100));
            video.WritePort(0x3B8, (byte)(0x01 | (random.Next(8) << 3)));
            Run(video.CyclesPerFrame - (video.CyclesPerFrame / 3));
            RecordFrame(scanned: true);
            RecordFrame(scanned: false);
        }

        // Recorded at bfdbef3da.
        Assert.AreEqual("1121E9496D418BCA", trace.ToString("X16"));

        void WriteRegister(int register, int value)
        {
            video.WritePort(0x3B4, (byte)register);
            video.WritePort(0x3B5, (byte)value);
        }

        void Run(int clocks)
        {
            for (int clock = 0; clock < clocks; clock++)
            {
                if ((clock % 67) == 0) { video.SelectMemory(Mda.MemoryAddress, value: null); }
                video.Clock();
                Add(video.ReadPort(0x3BA));
                Add(video.IsReady ? (byte)1 : (byte)0);
            }
        }

        void RecordFrame(bool scanned)
        {
            video.Render(frame, scanned);
            foreach (byte value in frame) { Add(value); }
        }

        void Add(byte value) => trace = (trace * 1_099_511_628_211) ^ value;
    }

    /// <summary>
    ///  The picture is 720 by 350 dots, 16 from the frame's edges, and the same drawn whole.
    /// </summary>
    [TestMethod]
    public void ThePictureHasItsSize()
    {
        Mda video = Create();
        for (int address = 0; address < 4000; address += 2)
        {
            video.Memory[address] = 0xDB;
            video.Memory[address + 1] = 0x07;
        }

        Run(video, frames: 3);
        uint[] scanned = Pixels(video, scanned: true);
        (int left, int top, int right, int bottom) = Bounds(video, scanned);
        (left, top, right, bottom).Should().Be((16, 16, 736, 366));
        Pixels(video, scanned: false).Should().Equal(scanned);

        // In the middle of the vertical sync too.
        for (int clock = 0; clock < 370 * 260 && !video.Crtc.VerticalSync; clock++) { video.Clock(); }
        for (int clock = 0; clock < 5 * 260; clock++) { video.Clock(); }
        video.Crtc.VerticalSync.Should().BeTrue();
        Pixels(video, scanned: false).Should().Equal(scanned);

        // And with the dot clock off there is none.
        video.WritePort(0x3B8, 0x28);
        Pixels(video, scanned: false).Distinct().Should().ContainSingle();
    }

    /// <summary>
    ///  An attribute's colors say no display, an underline or reverse video, and its bit 3 the intensity.
    /// </summary>
    /// <param name="attribute">The attribute.</param>
    /// <param name="dot">What a dot of the character shows as.</param>
    /// <param name="space">What the dots around it do.</param>
    /// <param name="underline">What those do on the line of the underline.</param>
    [TestMethod]
    [DataRow((byte)0x07, Normal, Dark, Dark)]
    [DataRow((byte)0x0F, Bright, Dark, Dark)]
    [DataRow((byte)0x02, Normal, Dark, Dark)]
    [DataRow((byte)0x01, Normal, Dark, Normal)]
    [DataRow((byte)0x09, Bright, Dark, Bright)]
    [DataRow((byte)0x71, Normal, Dark, Normal)]
    [DataRow((byte)0x70, Dark, Normal, Normal)]
    [DataRow((byte)0x78, Dark, Normal, Normal)]
    [DataRow((byte)0x00, Dark, Dark, Dark)]
    [DataRow((byte)0x08, Dark, Dark, Dark)]
    [DataRow((byte)0x87, Normal, Dark, Dark)]
    [DataRow((byte)0xF0, Dark, Bright, Bright)]
    public void AttributesShow(byte attribute, uint dot, uint space, uint underline)
    {
        // The character has the dot at the left of line 9, which is in the generator's second 2K.
        Mda video = Create(mode: 0x09, (0x41, 9, 0x80));
        video.Memory[0] = 0x41;
        video.Memory[1] = attribute;
        Run(video, frames: 3);
        uint[] pixels = Pixels(video, scanned: true);
        At(video, pixels, 0, 9).Should().Be(dot);
        At(video, pixels, 1, 9).Should().Be(space);
        At(video, pixels, 0, 1).Should().Be(space);
        At(video, pixels, 8, 12).Should().Be(underline);
    }

    /// <summary>
    ///  The ninth dot repeats the eighth for the codes C0 to DF alone.
    /// </summary>
    /// <param name="character">The code.</param>
    /// <param name="dot">The ninth dot.</param>
    [TestMethod]
    [DataRow((byte)0xBF, Dark)]
    [DataRow((byte)0xC0, Normal)]
    [DataRow((byte)0xDF, Normal)]
    [DataRow((byte)0xE0, Dark)]
    public void LinesMeet(byte character, uint dot)
    {
        Mda video = Create(mode: 0x29, (character, 3, 0x01));
        video.Memory[0] = character;
        video.Memory[1] = 0x07;
        Run(video, frames: 3);
        uint[] pixels = Pixels(video, scanned: true);
        At(video, pixels, 7, 3).Should().Be(Normal);
        At(video, pixels, 8, 3).Should().Be(dot);
    }

    /// <summary>
    ///  A blinking character is there for 16 frames and gone for 16, and the cursor for 8 and 8.
    /// </summary>
    [TestMethod]
    public void CharactersAndTheCursorBlink()
    {
        Mda video = Create(mode: 0x29, (0x41, 0, 0x80));
        video.Memory[0] = 0x41;
        video.Memory[1] = 0x87;
        SetCursor(video, 1);
        List<bool> characters = [];
        List<bool> cursors = [];
        for (int frame = 0; frame < 64; frame++)
        {
            Run(video, frames: 1);
            uint[] pixels = Pixels(video, scanned: false);
            characters.Add(At(video, pixels, 0, 0) == Normal);
            cursors.Add(At(video, pixels, 9, 11) == Normal);
        }

        Runs(characters)[..2].Should().Equal([16, 16]);
        Runs(cursors)[..4].Should().Equal([8, 8, 8, 8]);
    }

    /// <summary>
    ///  With the video off, only the cursor shows, as its dots come in after the attribute's latch.
    /// </summary>
    [TestMethod]
    public void TheCursorShowsWithTheVideoOff()
    {
        Mda video = Create(mode: 0x01, (0x41, 0, 0xFF));
        video.Memory[0] = 0x41;
        video.Memory[1] = 0x07;
        SetCursor(video, 1);
        bool hasCursor = false;
        for (int frame = 0; frame < 16; frame++)
        {
            Run(video, frames: 1);
            uint[] pixels = Pixels(video, scanned: false);
            At(video, pixels, 0, 0).Should().Be(Dark);
            hasCursor |= At(video, pixels, 9, 11) == Normal;
        }

        hasCursor.Should().BeTrue();
    }

    /// <summary>
    ///  A cycle at the memory or the 6845 waits for the character's end, for from 8 to 16 dots, and never ends while
    ///  the mode register stops the clock.
    /// </summary>
    /// <param name="isPort">Whether the cycle is at a port of the 6845.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CyclesWait(bool isPort)
    {
        Mda video = Create();
        HashSet<int> waits = [];
        for (int count = 0; count < 1000; count++)
        {
            Select();
            int clocks = 0;
            while (!video.IsReady)
            {
                video.Clock();
                clocks++;
            }

            waits.Add(clocks);
            video.Clock();
        }

        waits.Should().BeEquivalentTo([3, 4, 5]);
        video.WritePort(0x3B8, 0);
        Select();
        for (int count = 0; count < 1000; count++) { video.Clock(); }
        video.IsReady.Should().BeFalse();

        void Select()
        {
            if (isPort)
            {
                video.SelectPort(0x3B4).Should().BeTrue();
            }
            else
            {
                video.SelectMemory(Mda.MemoryAddress, value: null);
            }
        }
    }

    /// <summary>
    ///  The 4K of memory is there eight times, the 6845 at each pair of ports to 3B7, and no other port waits.
    /// </summary>
    [TestMethod]
    public void AddressesRepeat()
    {
        Mda video = Create();
        video.WriteMemory(0xB7123, 0x5A);
        video.PeekMemory(0xB0123).Should().Be(0x5A);
        video.AreaAt(0xB7FFF).Should().Be(PcMemoryArea.Video);
        video.AreaAt(0xB8000).Should().Be(PcMemoryArea.Empty);
        video.WritePort(0x3B0, 0x0E);
        video.WritePort(0x3B7, 0x12);
        video.ReadPort(0x3B5).Should().Be(0x12);
        video.SelectPort(0x3B8).Should().BeFalse();
        video.HasPort(0x3BF).Should().BeTrue();
        video.HasPort(0x3C0).Should().BeFalse();
        video.ReadPort(0x3B9).Should().Be(0xFF);
    }

    /// <summary>
    ///  The status port shows the horizontal drive in bit 0 and the dots in bit 3, with bits 1 and 2 at 0.
    /// </summary>
    [TestMethod]
    public void StatusShowsTheDots()
    {
        Mda video = Create();
        Statuses().Order().Should().Equal((byte)0xF0, (byte)0xF1);
        video.Memory.AsSpan().Fill(value: 0x07);
        video.Memory[0] = 0xDB;
        Statuses().Order().Should().Equal((byte)0xF0, (byte)0xF1, (byte)0xF8);

        HashSet<byte> Statuses()
        {
            HashSet<byte> found = [];
            for (int clock = 0; clock < video.CyclesPerFrame * 2; clock++)
            {
                video.Clock();
                found.Add(video.ReadPort(0x3BA));
            }

            return found;
        }
    }

    /// <summary>
    ///  The printer takes the data as the strobe's bit goes to 1, and its acknowledgment asks for interrupt 7 when the
    ///  control latch allows it.
    /// </summary>
    [TestMethod]
    public void ThePortPrints()
    {
        Mda video = Create();
        video.Printer.Port.Device.Watched = true;
        video.ReadPort(0x3BD).Should().Be(0xDF);
        video.WritePort(0x3BC, (byte)'A');
        video.ReadPort(0x3BC).Should().Be((byte)'A');
        video.WritePort(0x3BE, 0x0C);
        video.Printer.Port.Device.TakeWatched().Should().BeEmpty();
        video.WritePort(0x3BE, 0x0D);
        video.WritePort(0x3BE, 0x0C);
        video.Printer.Port.Device.TakeWatched().Should().Equal((byte)'A');
        video.ReadPort(0x3BE).Should().Be(0xEC);
        video.ReadPort(0x3BD).Should().Be(0x9F, "the printer acknowledges");
        video.InterruptRequests.Should().Be(0);
        video.WritePort(0x3BE, 0x1C);
        video.InterruptRequests.Should().Be(0x80);
        for (int clock = 0; clock < 50; clock++) { video.Clock(); }
        video.InterruptRequests.Should().Be(0);
        video.ReadPort(0x3BD).Should().Be(0xDF);
        video.Reset();
        video.ReadPort(0x3BE).Should().Be(0xE0);
    }

    /// <summary>
    ///  The MDA's printer port has the same divider phase whether the channel sleeps or clocks it directly.
    /// </summary>
    /// <param name="at">Whether the card is on the AT channel.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PrinterDividerMatchesTheContinuouslyClockedCard(bool at)
    {
        Mda video = Create();
        Mda reference = Create();
        (Pic8259 interrupts, Action<byte?> clock) = CreateChannel(at, new(video, printer: null, game: null, serial: null));
        Random random = new(0x3BC);
        int nextStrobe = 87;
        int clearStrobe = 0;
        for (int cycle = 0; cycle < 2_000; cycle++)
        {
            byte? control = cycle == clearStrobe ? (byte)0x10 : null;
            if (cycle == nextStrobe)
            {
                nextStrobe += random.Next(31, 79);
                if ((cycle & 1) != 0)
                {
                    // This host strobe leaves the divider untouched.
                    video.Printer.Port.Strobe(0x57);
                    reference.Printer.Port.Strobe(0x57);
                }
                else
                {
                    control = 0x11;
                    clearStrobe = cycle + 1;
                }
            }

            if (cycle == 1_603)
            {
                SlowPrinter printer = new(37);
                SlowPrinter referencePrinter = new(37);
                printer.Strobe(0x58);
                referencePrinter.Strobe(0x58);
                video.Printer.Port.Connect(printer);
                reference.Printer.Port.Connect(referencePrinter);
            }

            clock(control);
            if (control is { } value) { reference.WritePort(0x3BE, value); }
            reference.Clock();
            Assert.AreEqual(reference.ReadPort(0x3BD), video.ReadPort(0x3BD), $"Channel clock {cycle}");
            Assert.AreEqual(reference.InterruptRequests, interrupts.Requests & 0x80, $"Channel clock {cycle}");
        }
    }

    /// <summary>
    ///  The Printer Adapter has the same port at 378h, and again four ports higher, as it doesn't see A2.
    /// </summary>
    [TestMethod]
    public void ThePrinterAdapterHasThePort()
    {
        PcPrinterAdapter card = new();
        Enumerable.Range(0, 0x400).Where(card.HasPort).Should().Equal(Enumerable.Range(0x378, 8));
        card.Printer.Port.Device.Watched = true;
        card.ReadPort(0x379).Should().Be(0xDF);
        card.WritePort(0x37C, (byte)'B');
        card.ReadPort(0x378).Should().Be((byte)'B');
        card.WritePort(0x37A, 0x1D);
        card.ReadPort(0x37E).Should().Be(0xFD);
        card.Printer.Port.Device.TakeWatched().Should().Equal((byte)'B');
        card.InterruptRequests.Should().Be(0x80);
        for (int clock = 0; clock < 50; clock++) { card.Clock(); }
        card.InterruptRequests.Should().Be(0);
        card.Reset();
        card.ReadPort(0x37A).Should().Be(0xE0);
    }

    private static Mda Create(byte mode = 0x29, params ReadOnlySpan<(int Character, int Row, int Dots)> font)
    {
        byte[] characters = new byte[PcRoms.CharacterSize];
        characters.AsSpan(0xDB << 3, 8).Fill(0xFF);
        characters.AsSpan(0x800 | (0xDB << 3), 8).Fill(0xFF);
        foreach ((int character, int row, int dots) in font)
        {
            characters[(character << 3) | (row & 7) | ((row & 8) << 8)] = (byte)dots;
        }

        Mda video = new(characters);
        video.WritePort(0x3B8, mode);
        for (int register = 0; register < s_crtc.Length; register++)
        {
            video.WritePort(0x3B4, (byte)register);
            video.WritePort(0x3B5, s_crtc[register]);
        }

        return video;
    }

    private static (Pic8259 Interrupts, Action<byte?> Clock) CreateChannel(bool at, PcCards cards)
    {
        if (at)
        {
            AtRoms roms = new(new byte[AtRoms.HalfSize], new byte[AtRoms.HalfSize], new byte[PcRoms.CharacterSize]);
            AtBus bus = new(roms, new() { Adapter = PcAdapter.Mda }, cards);
            int phase = 0;
            return (bus.Interrupts, control =>
            {
                if (control is { } value)
                {
                    ((ISignaledBus<uint, ushort, I80286BusAccess>)bus)
                        .Write(0x3BE, new(I80286BusCycle.IoWrite, IsWord: false, IsLocked: false), value);
                }

                do
                {
                    bus.StepClock(isHoldAcknowledged: false, isShutDown: false);
                    phase += 35;
                }
                while (phase < 44);

                phase -= 44;
            });
        }

        PcBus pc = new(PcMachineTests.EmptyRoms, new() { Adapter = PcAdapter.Mda }, cards);
        pc.Keyboard.HoldClock = false;
        return (pc.Interrupts, control =>
        {
            if (control is { } value)
            {
                I8086BusAccess access = new() { Cycle = I8086BusCycle.IoWrite };
                ((ISignaledBus<uint, ushort, I8086BusAccess>)pc).Write(0x3BE, access, value);
                pc.Clock(I8086BusState.T4, I8086BusCycle.IoWrite, address: 0x3BE, data: value, isLocked: false);
            }
            else
            {
                pc.Clock(I8086BusState.Idle, I8086BusCycle.None, address: 0, data: 0, isLocked: false);
            }
        });
    }

    private static void SetCursor(Mda video, byte address)
    {
        video.WritePort(0x3B4, 0x0E);
        video.WritePort(0x3B5, 0);
        video.WritePort(0x3B4, 0x0F);
        video.WritePort(0x3B5, address);
    }

    private static void Run(Mda video, int frames)
    {
        int count = video.Crtc.Fields;
        int clocks = 0;
        while (((video.Crtc.Fields - count) & 0x1F) < frames && clocks++ < 1_000_000) { video.Clock(); }
        clocks.Should().BeLessThan(1_000_000);
    }

    private static uint[] Pixels(Mda video, bool scanned)
    {
        byte[] bytes = new byte[video.Width * video.Height * 4];
        video.Render(bytes, scanned);
        uint[] pixels = new uint[video.Width * video.Height];
        for (int index = 0; index < pixels.Length; index++)
        {
            pixels[index] = ((uint)bytes[index * 4] << 16) | ((uint)bytes[(index * 4) + 1] << 8) | bytes[(index * 4) + 2];
        }

        return pixels;
    }

    private static uint At(Mda video, uint[] pixels, int x, int y) => pixels[((y + 16) * video.Width) + x + 16];

    private static (int Left, int Top, int Right, int Bottom) Bounds(Mda video, uint[] pixels)
    {
        int left = int.MaxValue;
        int top = int.MaxValue;
        int right = 0;
        int bottom = 0;
        for (int index = 0; index < pixels.Length; index++)
        {
            if (pixels[index] == Dark) { continue; }
            int x = index % video.Width;
            int y = index / video.Width;
            left = Math.Min(left, x);
            top = Math.Min(top, y);
            right = Math.Max(right, x + 1);
            bottom = Math.Max(bottom, y + 1);
        }

        return (left, top, right, bottom);
    }

    // The lengths of the runs of equal values, but for the first and the last, which are cut off.
    private static List<int> Runs(List<bool> values)
    {
        List<int> runs = [];
        for (int index = 0; index < values.Count; index++)
        {
            if (index == 0 || values[index] != values[index - 1]) { runs.Add(0); }
            runs[^1]++;
        }

        return runs[1..^1];
    }
}
