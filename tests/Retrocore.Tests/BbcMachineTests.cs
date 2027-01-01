// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Acorn;
using System.Runtime.InteropServices;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  The BBC Micro on its own ROMs: MAME's <c>bbcb</c> set, unzipped, in <c>RETROCORE_BBC_ROMS</c> or
///  <c>%USERPROFILE%\Retrocore\bbc-roms\extract\bbcb</c>, else the SDK's byte-identical builds.
/// </summary>
[TestClass]
public class BbcMachineTests
{
    /// <summary>
    ///  Gets the folder holding MAME's <c>bbcb</c> set's chips.
    /// </summary>
    internal static string RomDirectory => Environment.GetEnvironmentVariable("RETROCORE_BBC_ROMS")
        ?? Path.Join(ExternalTestData.Root, "bbc-roms", "extract", "bbcb");

    /// <summary>
    ///  Makes a machine at power-on, on the dumps or, without them, the SDK's byte-identical builds.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="filingSystem">
    ///  The filing system ROM for socket 0, or null for none; without the dumps, <c>dnfs120.rom</c> is DNFS's build.
    /// </param>
    /// <param name="diskInterface">Whether the 8271 is fitted; by default with the Model B.</param>
    /// <returns>The machine.</returns>
    internal static BbcMachine Machine(
        BbcModel model = BbcModel.ModelB,
        string? filingSystem = null,
        bool? diskInterface = null)
    {
        if (File.Exists(Path.Join(RomDirectory, "os12.rom")))
        {
            return new(BbcRoms.LoadFromDirectory(RomDirectory, filingSystem), model, diskInterface);
        }

        filingSystem?.Should().Be("dnfs120.rom", "the SDK builds DNFS 1.20 alone of the filing systems");
        return new(BbcSdkModules.Build(BbcSdkModules.SdkDirectory(directory: null), filingSystem is not null), model, diskInterface);
    }

    /// <summary>
    ///  Runs until the screen shows BASIC's <c>&gt;</c> prompt, for up to five emulated seconds.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The screen.</returns>
    internal static string[] RunToPrompt(BbcMachine machine)
    {
        for (int tenth = 0; tenth < 50; tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            string[] screen = machine.ReadTextScreen();
            if (screen.Any(line => line.StartsWith('>'))) { return screen; }
        }

        return machine.ReadTextScreen();
    }

    /// <summary>
    ///  Types text and waits until the keyboard is done, and half a second more.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text, with carriage returns for RETURN.</param>
    internal static void Type(BbcMachine machine, string text)
    {
        foreach (char c in text) { machine.Keyboard.Type((byte)c).Should().BeTrue($"the BBC has a key for {c}"); }
        while (machine.Keyboard.IsTyping) { machine.RunFor(TimeSpan.FromSeconds(0.05)); }
        machine.RunFor(TimeSpan.FromSeconds(0.5));
    }

    /// <summary>
    ///  Each model starts in mode 7 with its banner, its RAM, BASIC and the prompt.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="banner">The first line.</param>
    [TestMethod]
    [DataRow(BbcModel.ModelB, "BBC Computer 32K")]
    [DataRow(BbcModel.ModelA, "BBC Computer 16K")]
    public void PowerOnShowsBannerAndPrompt(BbcModel model, string banner)
    {
        BbcMachine machine = Machine(model);
        string[] screen = RunToPrompt(machine);
        string text = string.Join('\n', screen);
        machine.Video.Teletext.Should().BeTrue(text);
        screen[1].TrimEnd().Should().Be(banner, text);
        screen.Should().Contain(line => line.TrimEnd() == "BASIC", text);
        screen.Should().Contain(line => line.TrimEnd() == ">", text);
    }

    /// <summary>
    ///  A typed program runs.
    /// </summary>
    [TestMethod]
    public void TypedProgramRuns()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        Type(machine, "10 FOR I%=1 TO 3:PRINT I%*7;\"x\":NEXT\r");
        Type(machine, "RUN\r");
        string[] screen = machine.ReadTextScreen();
        string text = string.Join('\n', screen);
        screen.Should().Contain(line => line.TrimEnd() == "         7x", text);
        screen.Should().Contain(line => line.TrimEnd() == "        21x", text);
    }

    /// <summary>
    ///  BREAK keeps RAM, so OLD brings the program back; CTRL-BREAK starts afresh, as after power-on.
    /// </summary>
    [TestMethod]
    public void BreakKeepsTheProgramAndControlBreakClearsIt()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        Type(machine, "10 PRINT \"KEPT\"\r");
        machine.PressBreak();
        RunToPrompt(machine);
        Type(machine, "OLD\rLIST\r");
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "   10 PRINT \"KEPT\"");

        machine.Keyboard.Press(BbcKey.Control);
        machine.PressBreak();
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        machine.Keyboard.Release(BbcKey.Control);
        string[] screen = RunToPrompt(machine);
        string text = string.Join('\n', screen);
        screen[1].TrimEnd().Should().Be("BBC Computer 32K", text);
        machine.Bus.Peek(0x0E00).Should().Be(0x0D, "NEW leaves an empty program at PAGE");
        machine.Bus.Peek(0x0E01).Should().Be(0xFF);
    }

    /// <summary>
    ///  ADVAL reads the analogue channels and the fire buttons.
    /// </summary>
    [TestMethod]
    public void AdvalReadsTheJoystick()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        BbcAnalogue analogue = machine.Bus.Analogue ?? throw new AssertFailedException("The Model B has an analogue port.");
        analogue[0] = 0xC000;
        analogue[1] = 0x2000;
        analogue.Buttons = 1;
        machine.RunFor(TimeSpan.FromSeconds(0.2));
        Type(machine, "PRINT ADVAL(1) DIV 256;\",\";ADVAL(2) DIV 256;\",\";ADVAL(0) AND 3\r");
        machine.ReadTextScreen().Should().Contain(line => line.Trim() == "192,32,1");
    }

    /// <summary>
    ///  The uPD7002 samples its input as a conversion starts, and a 12-bit conversion keeps all twelve bits.
    /// </summary>
    [TestMethod]
    public void AnalogueSamplesAtTheStartWithTwelveBits()
    {
        BbcAnalogue analogue = new();
        analogue[0] = 0x4230;
        analogue.Write(0, 0x08);                // channel 0, 12 bits
        analogue[0] = 0xC000;                   // moved during the conversion
        for (int cycle = 0; cycle < 10_000; cycle++) { analogue.Tick(); }
        analogue.Read(1).Should().Be(0x42);
        analogue.Read(2).Should().Be(0x30);
    }

    /// <summary>
    ///  Lowercase letters (through CAPS LOCK) and symbols type as the BBC's keyboard makes them; the shifted
    ///  underscore key is the BBC's £, character 96.
    /// </summary>
    [TestMethod]
    public void KeyboardTypesSymbolsAndLowercase()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        Type(machine, "PRINT \"ab{}|~+*<>?=!#$%&'()@[]\\^_`;:,./\"\r");
        string[] screen = machine.ReadTextScreen();
        string text = string.Join('\n', screen);
        screen.Should().Contain(line => line.TrimEnd() == "ab{}|~+*<>?=!#$%&'()@[]\\^_£;:,./", text);
    }

    /// <summary>
    ///  Each mode's text reads back from screen memory, through the hardware scrolling the MOS uses once the screen is
    ///  full.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="columns">Its text columns.</param>
    /// <param name="rows">Its text rows.</param>
    [TestMethod]
    [DataRow(0, 80, 32)]
    [DataRow(1, 40, 32)]
    [DataRow(2, 20, 32)]
    [DataRow(3, 80, 25)]
    [DataRow(4, 40, 32)]
    [DataRow(5, 20, 32)]
    [DataRow(6, 40, 25)]
    [DataRow(7, 40, 25)]
    public void EveryModeShowsText(int mode, int columns, int rows)
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        Type(machine, $"MODE {mode}\r");
        Type(machine, "FOR I%=1 TO 40:PRINT \"L\";I%:NEXT\r");
        string[] screen = machine.ReadTextScreen();
        string text = string.Join('\n', screen);
        screen.Should().HaveCount(rows, text);
        screen.Should().AllSatisfy(line => line.Length.Should().Be(columns));
        screen.Should().Contain(line => line.TrimEnd() == "L40", text);
        screen.Should().Contain(line => line.TrimEnd() == ">", text);
    }

    /// <summary>
    ///  In mode 2 the palette shows logical colours; in mode 7 the teletext codes colour the text.
    /// </summary>
    [TestMethod]
    public void ColoursReachTheFrame()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        Type(machine, "MODE 2:GCOL 0,129:CLG\r");
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        CountColour(machine.Video.RenderBitmap(), 0xFF, 0, 0).Should().BeGreaterThan(100_000, "mode 2's red background");

        Type(machine, "MODE 7\r");
        Type(machine, "PRINT CHR$(130);\"GREEN\";CHR$(132);\"BLUE\"\r");
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        byte[] frame = machine.Video.RenderBitmap();
        CountColour(frame, 0, 0xFF, 0).Should().BeGreaterThan(100, "green teletext");
        CountColour(frame, 0, 0, 0xFF).Should().BeGreaterThan(100, "blue teletext");
    }

    /// <summary>
    ///  A frame drawn from memory, rather than as the beam scanned it, shows the same picture (here with the blinking
    ///  cursor turned off).
    /// </summary>
    [TestMethod]
    public void UnscannedFrameMatchesScanned()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        Type(machine, "MODE 1:VDU 23,1,0;0;0;0;:PRINT \"HELLO WORLD\"\r");
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        byte[] drawn = new byte[machine.Video.Width * machine.Video.Height * 4];
        machine.Video.Render(drawn, scanned: false);
        CountColour(drawn, 0xFF, 0xFF, 0xFF).Should().Be(CountColour(machine.Video.RenderBitmap(), 0xFF, 0xFF, 0xFF));
        CountColour(drawn, 0xFF, 0xFF, 0xFF).Should().BeGreaterThan(100);
    }

    /// <summary>
    ///  Turning the cursor off in mode 7, which sets the cursor skew to 3, leaves the text where it was: teletext's
    ///  delay is the hardware's own.
    /// </summary>
    [TestMethod]
    public void Mode7TextStaysWithTheCursorOff()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        Type(machine, "CLS:PRINT \"HELLO\"\r");
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        int before = LeftmostLit(machine.Video.RenderBitmap());
        Type(machine, "VDU 23,1,0;0;0;0;\r");
        machine.RunFor(TimeSpan.FromSeconds(0.1));
        LeftmostLit(machine.Video.RenderBitmap()).Should().Be(before);
    }

    /// <summary>
    ///  An access to a 1 MHz device stretches the CPU's cycle until it ends with a 1 MHz cycle: by one 2 MHz cycle
    ///  when it starts on the 1 MHz clock's phase, by two when it starts off it. FRED, JIM and the slow parts of
    ///  SHEILA stretch; RAM, the ROMs, ROMSEL and the Tube's addresses do not.
    /// </summary>
    [TestMethod]
    public void SlowDevicesStretchTheCycle()
    {
        BbcMachine machine = Machine();
        BbcBus bus = machine.Bus;
        long Extra(ushort address)
        {
            long before = bus.Cycles;
            bus.Read(address);
            return bus.Cycles - before;
        }

        foreach (ushort slow in (ushort[])[0xFC00, 0xFD00, 0xFE00, 0xFE40, 0xFE60, 0xFEC0])
        {
            // Every stretch ends on the 1 MHz edge, an odd count: an access from there is off the phase, and one a
            // cycle later is on it.
            Extra(slow);
            (bus.Cycles & 1).Should().Be(1);
            Extra(slow).Should().Be(2, $"&{slow:X4} off the 1 MHz phase");
            bus.Tick();
            Extra(slow).Should().Be(1, $"&{slow:X4} on the 1 MHz phase");
        }

        foreach (ushort fast in (ushort[])[0x1000, 0x8000, 0xC000, 0xFE30, 0xFEE0, 0xFF00])
        {
            Extra(fast).Should().Be(0, $"&{fast:X4} is on the 2 MHz bus");
        }
    }

    /// <summary>
    ///  The system VIA's CB2 output is the 6845's light pen strobe: only its rising edge latches the address being
    ///  drawn into R16 and R17.
    /// </summary>
    [TestMethod]
    public void Cb2RisingEdgeStrobesTheLightPen()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        BbcBus bus = machine.Bus;
        int LightPen()
        {
            bus.Write(0xFE00, 16);
            int high = bus.Read(0xFE01);
            bus.Write(0xFE00, 17);
            return (high << 8) | bus.Read(0xFE01);
        }

        int controls = bus.Read(0xFE4C) & 0x1F;
        bus.Write(0xFE4C, (byte)(controls | 0xE0));         // CB2 held high: no edge yet
        int before = LightPen();
        machine.RunFor(TimeSpan.FromMilliseconds(3));
        bus.Write(0xFE4C, (byte)(controls | 0xE0));         // still high: no edge, nothing latched
        LightPen().Should().Be(before);

        bus.Write(0xFE4C, (byte)(controls | 0xC0));         // CB2 low
        LightPen().Should().Be(before, "a falling edge latches nothing");
        bus.Write(0xFE4C, (byte)(controls | 0xE0));         // CB2 high: the rising edge
        int latched = LightPen();
        latched.Should().NotBe(before, "the beam moved on in 3 ms, and the rising edge latched where it is now");
        latched.Should().BeInRange(0x2000, 0x3FFF, "mode 7's addresses have bit 13 set");
    }

    /// <summary>
    ///  Teletext's steady (&amp;09) is set-at: a held mosaic in its own cell is shown steady while flash hides the
    ///  ones before it.
    /// </summary>
    [TestMethod]
    public void SteadyIsSetAt()
    {
        BbcTeletext teletext = new(TeletextRom());
        teletext.StartField();                              // the flash timer's hidden phase
        teletext.StartLine();
        foreach (int code in (int[])[0x11, 0x1E, 0x08])     // red graphics, hold, flash
        {
            teletext.Character(code, oddField: false);
        }

        teletext.Character(0x7F, oddField: false).Should().Be(0, "flash hides the mosaic");
        teletext.Character(0x09, oddField: false).Should().NotBe(0, "steady shows the held mosaic in its own cell");
    }

    /// <summary>
    ///  A field starts on a top row: double height in the last row of the field before does not make the first row a
    ///  bottom row, which would hide its normal-height text.
    /// </summary>
    [TestMethod]
    public void FieldStartsOnATopRow()
    {
        BbcTeletext teletext = new(TeletextRom());
        teletext.StartField();
        for (int line = 0; line < 10; line++)
        {
            teletext.StartLine();
            teletext.Character(0x0D, oddField: false);      // double height on every line of the row
        }

        teletext.StartField();
        teletext.StartLine();
        teletext.Character('A', oddField: false).Should().NotBe(0);
    }

    /// <summary>
    ///  Concealed text stays hidden until the next colour code: a black background code after conceal does not show
    ///  it, as the BBC has no reveal, and a colour code after the text shows the text after it again.
    /// </summary>
    [TestMethod]
    public void ConcealHoldsUntilAColourCode()
    {
        BbcTeletext teletext = new(TeletextRom());
        teletext.StartField();
        teletext.StartLine();
        foreach (int code in (int[])[0x01, 0x1D, 0x18, 0x1C])  // red, new background, conceal, black background
        {
            teletext.Character(code, oddField: false);
        }

        teletext.Character('A', oddField: false).Should().Be(0, "still concealed");
        teletext.Character(0x02, oddField: false);              // green ends the conceal, after itself
        teletext.Character('A', oddField: false).Should().NotBe(0);
    }

    /// <summary>
    ///  Mode 7's cursor sits on the character at the text cursor: teletext lags its address by three characters, and
    ///  the MOS's cursor matches with a skew of 2 and segment 1 (&amp;4B). Segment 2 alone (&amp;2B, which the MOS
    ///  never sets) covers the next two characters instead.
    /// </summary>
    /// <param name="control">The video ULA's control register, set with *FX 154.</param>
    /// <param name="from">The cursor's first column after the text cursor's.</param>
    /// <param name="characters">The characters it covers.</param>
    [TestMethod]
    [DataRow(0x4B, 0, 1)]
    [DataRow(0x2B, 1, 2)]
    public void Mode7CursorSegments(int control, int from, int characters)
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);

        // A steady cursor (R10 &12) on the second of two Bs, held there by a loop.
        Type(machine, $"VDU 23,0,10,&12;0;0;0;:*FX154,{control}\r");
        RunToPrompt(machine);
        Type(machine, "CLS:PRINT\"BB\";:VDU 31,1,0:REPEAT UNTIL FALSE\r");
        machine.RunFor(TimeSpan.FromSeconds(0.2));
        byte[] frame = machine.Video.RenderBitmap();

        int width = BbcVideo.FrameWidth;
        bool Lit(int x, int y) => frame[(((y * width) + x) * 4) + 1] > 0x80;
        int cursorLeft = -1;
        int cursorRight = -1;
        List<int> glyph = [];
        for (int y = 0; y < 120; y++)
        {
            List<int> lit = [.. Enumerable.Range(0, width).Where(x => Lit(x, y))];
            if (lit.Count == 0) { continue; }
            bool run = lit.Count >= 8 && lit[^1] - lit[0] + 1 == lit.Count;
            if (run && cursorLeft < 0)
            {
                cursorLeft = lit[0];
                cursorRight = lit[^1] + 1;
            }
            else if (!run)
            {
                glyph.AddRange(lit);
            }
        }

        cursorLeft.Should().BeGreaterThanOrEqualTo(0, "the cursor shows");
        glyph.Should().NotBeEmpty();
        glyph.Sort();
        int split = Enumerable.Range(1, glyph.Count - 1).First(index => glyph[index] - glyph[index - 1] > 2);
        int first = glyph[0];
        int second = glyph[split];
        int pitch = second - first;
        (cursorRight - cursorLeft).Should().Be(characters * pitch, "the characters the segments cover");

        // The second B's cell starts at most a pitch before its first lit dot; the cursor starts that cell's start
        // plus its columns past the text cursor.
        int offset = cursorLeft - (from * pitch) - second;
        offset.Should().BeInRange(-pitch + 1, 0, "the cursor starts on the cell it should");
    }

    // A teletext character ROM with every dot lit but the space's.
    private static byte[] TeletextRom()
    {
        byte[] rom = new byte[960];
        rom.AsSpan(10).Fill(0x1F);
        return rom;
    }

    /// <summary>
    ///  A frame drawn from video memory is opaque everywhere, as <see cref="Retrocore.Machines.IVideoSource"/> asks,
    ///  even where the beam does not reach: here a short vertical total leaves the lower rows undrawn.
    /// </summary>
    [TestMethod]
    public void UnscannedFrameIsOpaque()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        machine.Bus.Write(0xFE00, 4);                       // the 6845's vertical total
        machine.Bus.Write(0xFE01, 10);
        byte[] pixels = new byte[BbcVideo.FrameWidth * BbcVideo.FrameHeight * 4];
        machine.Video.Render(pixels, scanned: false);
        int transparent = 0;
        for (int index = 3; index < pixels.Length; index += 4)
        {
            if (pixels[index] != 0xFF) { transparent++; }
        }

        transparent.Should().Be(0);
    }

    /// <summary>
    ///  Unscanned rendering clears any prior caller pixel contents outside the beam's reach to opaque black, renders
    ///  Mode 7 teletext identically to beam-scanned output under both slow and fast 6845 clocks (including unaligned
    ///  caller spans) without allocating a 1.62 MB LOH buffer, and allocates zero bytes for scanned rendering.
    /// </summary>
    [TestMethod]
    public void UnscannedFrameClearsPriorBytesAndAvoidsLargeObjectAllocation()
    {
        byte[] ram = new byte[0x8000];
        ram[0x7C00] = 0x01;                                 // Teletext alpha red
        ram[0x7C01] = (byte)'A';
        ram[0x7C02] = 0x02;                                 // Teletext alpha green
        ram[0x7C03] = (byte)'B';

        byte[] rom = new byte[960];
        rom.AsSpan(((byte)'A' - 32) * 10, 10).Fill(0x10);   // leftmost glyph column only
        rom.AsSpan(((byte)'B' - 32) * 10, 10).Fill(0x01);   // rightmost glyph column only

        BbcVideo video = new(ram, rom);
        video.Write(0, 0x4B);                               // Mode 7 teletext, 1 MHz 6845
        ReadOnlySpan<(byte Register, byte Value)> registers =
        [
            (0, 63), (1, 40), (2, 51), (3, 0x24),
            (4, 10), (6, 4), (7, 8), (9, 18),               // short vertical total leaves bottom rows undrawn
            (12, 0x28), (13, 0x00)                          // Mode 7 start address -> $7C00
        ];

        foreach ((byte register, byte value) in registers)
        {
            video.Crtc.Write(0, register);
            video.Crtc.Write(1, value);
        }

        for (int cycle = 0; cycle < BbcTiming.CyclesPerFrame * 2; cycle++)
        {
            video.Advance((cycle & 1) != 0);
        }

        int byteLength = BbcVideo.FrameWidth * BbcVideo.FrameHeight * 4;
        byte[] scannedFrame = new byte[byteLength];
        video.Render(scannedFrame, scanned: true);

        byte[] pixels = new byte[byteLength];
        Array.Fill(pixels, (byte)0xAA);
        video.Render(pixels, scanned: false);

        // Undrawn bottom row must be cleared to opaque black [0, 0, 0, 0xFF], and active rows must show red/green glyphs.
        int lastRow = (BbcVideo.FrameHeight - 1) * BbcVideo.FrameWidth * 4;
        pixels.AsSpan(lastRow, 4).ToArray().Should().Equal(0x00, 0x00, 0x00, 0xFF);
        CountColour(pixels, 0xFF, 0x00, 0x00).Should().BeGreaterThan(0);
        CountColour(pixels, 0x00, 0xFF, 0x00).Should().BeGreaterThan(0);
        pixels.Should().Equal(scannedFrame);

        byte[] unalignedBacking = new byte[byteLength + 1];
        Span<byte> unaligned = unalignedBacking.AsSpan(1, byteLength);
        unaligned.Fill(0xAA);
        video.Render(unaligned, scanned: false);
        unaligned.ToArray().Should().Equal(scannedFrame);

        void RenderScanned() => video.Render(pixels, scanned: true);
        void RenderDirect() => video.Render(pixels, scanned: false);

        RenderScanned();
        Allocations.During(RenderScanned).Should().Be(0);

        RenderDirect();
        Allocations.During(RenderDirect).Should().BeLessThan(1024, "only tiny CRTC/teletext clones allocate, never a 1.62 MB LOH frame");

        // Exercise FastClock (width = 8, shift = 1) teletext path with 2 MHz horizontal CRTC timing.
        video.Write(0, 0x5B);
        foreach ((byte register, byte value) in (ReadOnlySpan<(byte, byte)>)[(0, 127), (1, 80), (2, 98), (3, 0x28)])
        {
            video.Crtc.Write(0, register);
            video.Crtc.Write(1, value);
        }

        for (int cycle = 0; cycle < BbcTiming.CyclesPerFrame * 2; cycle++)
        {
            video.Advance((cycle & 1) != 0);
        }

        video.Render(scannedFrame, scanned: true);
        Array.Fill(pixels, (byte)0xAA);
        video.Render(pixels, scanned: false);
        pixels.AsSpan(lastRow, 4).ToArray().Should().Equal(0x00, 0x00, 0x00, 0xFF);
        CountColour(pixels, 0xFF, 0x00, 0x00).Should().BeGreaterThan(0);
        CountColour(pixels, 0x00, 0xFF, 0x00).Should().BeGreaterThan(0);
        pixels.Should().Equal(scannedFrame);
    }

    /// <summary>
    ///  Preserves scanned and direct frame bytes, including the line where the palette, skew and ULA clock change.
    /// </summary>
    /// <param name="control">The starting ULA control byte.</param>
    /// <param name="raster">The last raster line of each character row.</param>
    /// <param name="expected">The combined frame hash prefix.</param>
    [TestMethod]
    [DataRow(0xFC, 7, "A5FD9D55523D1A18566304ED8A8015AA3D7C9C57", DisplayName = "Mode 0")]
    [DataRow(0xF8, 7, "EBB6FF6CA67FD8A14B19F78BC04EC0358532C7A0", DisplayName = "Mode 1")]
    [DataRow(0xF4, 7, "E09A5DA75B6E41D76C4468C00345A30E143A0ABD", DisplayName = "Mode 2")]
    [DataRow(0xFC, 9, "F9AD1B156683C0D312FBF15DF8A15840834A5255", DisplayName = "Mode 3")]
    [DataRow(0xE8, 7, "E72A7261959BA94AB5B439430F88B61D30C5EFFE", DisplayName = "Mode 4")]
    [DataRow(0xE4, 7, "8698F03E629CEBFD8479D781B362FD5992FD8114", DisplayName = "Mode 5")]
    [DataRow(0xE8, 9, "4672595A3C57D6C5C71525753FB4F4B44D4678E0", DisplayName = "Mode 6")]
    [DataRow(0xEB, 18, "FDAA9B9F54F62FC9CB7A7CA5BB6A752483A18AF0", DisplayName = "Mode 7")]
    [DataRow(0xFB, 18, "ECDDC158E18C02DC3EE2D32EC085E1564E448EAE", DisplayName = "Fast teletext")]
    [DataRow(0xE0, 7, "7C7CBA3FC9D931CC74C75654FF6507025F5336DD", DisplayName = "2 MHz pixel clock")]
    public void FramePixelsMatchBeforeAndAfterMidlineChanges(int control, int raster, string expected)
    {
        byte[] ram = new byte[0x8000];
        byte[] rom = new byte[960];
        Random random = new(6845);
        random.NextBytes(ram);
        random.NextBytes(rom);

        BbcVideo video = new(ram, rom);
        video.Write(0, (byte)control);
        for (int index = 0; index < 16; index++)
        {
            video.Write(1, (byte)((index << 4) | (index ^ 7)));
        }

        bool teletext = video.Teletext;
        byte startHigh = teletext ? (byte)0x28 : (byte)0x0C;
        byte[] registers =
        [
            (byte)(video.FastClock ? 127 : 63), (byte)(video.FastClock ? 80 : 40),
            (byte)(video.FastClock ? 102 : 51), (byte)(video.FastClock ? 0x28 : 0x24),
            30, 2, 25, 28, (byte)(teletext ? 0x93 : 0x50), (byte)raster, 0, (byte)raster,
            startHigh, 0, startHigh, 10
        ];

        for (int index = 0; index < registers.Length; index++)
        {
            video.Crtc.Write(0, (byte)index);
            video.Crtc.Write(1, registers[index]);
        }

        for (int cycle = 0; cycle < BbcTiming.CyclesPerFrame * 2; cycle++)
        {
            video.Advance((cycle & 1) != 0);
        }

        // Golden bytes come from the scalar renderer, before specializing character drawing, but for the halves of
        // characters in which the ULA is written, mode 7's added line, and the last frame's pixels from the beam on.
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        byte[] frame = video.RenderBitmap();
        hash.AppendData(frame);
        video.Render(frame, scanned: false);
        hash.AppendData(frame);

        // Wait for a displayed character inside the frame, then change the registers before the next character.
        int sinceSync = -BbcTiming.CyclesPerFrame;
        bool horizontal = video.Crtc.HorizontalSync;
        bool changed = false;
        for (int cycle = 0; cycle < BbcTiming.CyclesPerFrame; cycle++)
        {
            bool stepped = video.FastClock || (cycle & 1) != 0;
            video.Advance((cycle & 1) != 0);
            bool nextHorizontal = video.Crtc.HorizontalSync;
            sinceSync = nextHorizontal && !horizontal ? 0 : sinceSync + 1;
            horizontal = nextHorizontal;
            if (sinceSync != 48 || !stepped || !video.Crtc.Displayed || (!teletext && (video.Crtc.RowAddress & 8) != 0))
            {
                continue;
            }

            video.Write(0, (byte)(control ^ 0x11));
            video.Write(1, 0x02);
            video.Crtc.Write(0, 8);
            video.Crtc.Write(1, (byte)(registers[8] ^ 0x30));
            for (int next = cycle + 1; next <= cycle + 24; next++)
            {
                if (next == cycle + 13) { video.Write(0, (byte)(control ^ 0x13)); }
                video.Advance((next & 1) != 0);
            }

            changed = true;
            break;
        }

        changed.Should().BeTrue("the ULA writes must occur while a line is being drawn");
        video.Render(frame, scanned: true);
        hash.AppendData(frame);
        Convert.ToHexString(hash.GetHashAndReset().AsSpan(0, 20)).Should().Be(expected);
    }

    /// <summary>
    ///  A picture that doesn't change looks the same wherever the beam is: the line that the beam is on shows the last
    ///  frame's pixels from there on.
    /// </summary>
    /// <param name="control">The ULA control byte.</param>
    /// <param name="interlace">R8.</param>
    [TestMethod]
    [DataRow(0xF4, 0x01, DisplayName = "Mode 2, interlaced")]
    [DataRow(0xF4, 0x00, DisplayName = "Mode 2")]
    [DataRow(0xE4, 0x01, DisplayName = "Mode 5, interlaced")]
    [DataRow(0xEB, 0x93, DisplayName = "Mode 7")]
    public void SteadyPictureHasNoGapAtTheBeam(int control, int interlace)
    {
        byte[] ram = new byte[0x8000];
        byte[] rom = new byte[960];
        ram.AsSpan().Fill(0x21);
        rom.AsSpan().Fill(0x1F);
        BbcVideo video = new(ram, rom);
        video.Write(0, (byte)control);
        for (int index = 0; index < 16; index++) { video.Write(1, (byte)((index << 4) | (index & 1))); }
        bool fast = video.FastClock;
        ReadOnlySpan<byte> registers = video.Teletext
            ? [63, 40, 51, 0x24, 30, 2, 25, 27, (byte)interlace, 18, 0x20, 0, 0x28, 0]
            : [(byte)(fast ? 127 : 63), (byte)(fast ? 80 : 40), (byte)(fast ? 98 : 49), (byte)(fast ? 0x28 : 0x24),
                38, 0, 32, 34, (byte)interlace, 7, 0x20, 0, 0x06, 0];

        for (int register = 0; register < registers.Length; register++)
        {
            video.Crtc.Write(0, (byte)register);
            video.Crtc.Write(1, registers[register]);
        }

        int cycle = 0;
        Run(BbcTiming.CyclesPerFrame * 6);
        byte[] settled = video.RenderBitmap();
        MemoryMarshal.Cast<byte, uint>(settled).Count(BbcVideo.BlackRgba).Should().BeLessThan(BbcVideo.FrameWidth * BbcVideo.FrameHeight);

        // Two fields, at places all along the lines.
        for (int place = 0; place < 80; place++)
        {
            Run(1013);
            video.RenderBitmap().AsSpan().SequenceEqual(settled).Should().BeTrue($"cycle {cycle} shows the same picture");
        }

        void Run(int cycles)
        {
            for (int end = cycle + cycles; cycle < end; cycle++) { video.Advance((cycle & 1) != 0); }
        }
    }

    /// <summary>
    ///  Mode 7's fields are 312 and 313 lines, with their vertical syncs 312.5 lines apart, and show on the pixel rows
    ///  between each other's. Without interlace there are 312 lines.
    /// </summary>
    /// <param name="interlace">R8.</param>
    /// <param name="halfLines">The half lines from one vertical sync to the next.</param>
    /// <param name="sync">Where the horizontal sync is, R2, before or after the line's middle.</param>
    [TestMethod]
    [DataRow(0x93, 625, 51)]
    [DataRow(0x91, 625, 51)]
    [DataRow(0x91, 625, 0)]
    [DataRow(0x91, 625, 20)]
    [DataRow(0x91, 625, 32)]
    [DataRow(0x90, 624, 51)]
    public void FieldsAreAsLongAsTheirInterlace(int interlace, int halfLines, int sync)
    {
        // Rows of 10 lines, which every other one of 20 rasters makes in interlace sync and video mode.
        byte raster = interlace == 0x93 ? (byte)18 : (byte)9;
        byte[] ram = new byte[0x8000];
        byte[] rom = new byte[960];
        ram.AsSpan().Fill(0x21);
        rom.AsSpan().Fill(0x1F);
        BbcVideo video = new(ram, rom);
        video.Write(0, 0x4B);
        byte columns = sync == 0 ? (byte)40 : (byte)Math.Min(40, sync - 4);
        byte[] registers =
            [63, columns, (byte)sync, 0x24, 30, 2, 25, 27, (byte)interlace, raster, 0x20, 0, 0x28, 0];

        for (int register = 0; register < registers.Length; register++)
        {
            video.Crtc.Write(0, (byte)register);
            video.Crtc.Write(1, registers[register]);
        }

        List<int> starts = [];
        for (int cycle = 0; starts.Count < 8; cycle++)
        {
            bool was = video.VerticalSync;
            video.Advance((cycle & 1) != 0);
            if (video.VerticalSync && !was) { starts.Add(cycle); }
        }

        video.CyclesPerFrame.Should().Be(halfLines * 64);
        for (int i = 3; i < starts.Count; i++) { (starts[i] - starts[i - 1]).Should().Be(halfLines * 64); }

        // The picture's 250 lines take 500 rows, but for blank ones at a character's end, and the fields' lines alternate.
        byte[] frame = video.RenderBitmap();
        List<int> rows = [];
        for (int row = 0; row < BbcVideo.FrameHeight; row++)
        {
            Span<uint> pixels = MemoryMarshal.Cast<byte, uint>(frame.AsSpan(row * BbcVideo.FrameWidth * 4, BbcVideo.FrameWidth * 4));
            if (pixels.IndexOfAnyExcept(0xFF000000) >= 0)
            {
                rows.Add(row);
            }
        }

        (rows[0] & 1).Should().Be(0, "the even field's first line is the higher");
        rows.Take(16).Should().Equal(Enumerable.Range(rows[0], 16));
        (rows[^1] - rows[0] + 1).Should().BeInRange(490, 500);
    }

    /// <summary>
    ///  The CPU sees a VIA's interrupt half a 1 MHz cycle after its flag, and an access that clears the flag only after
    ///  the cycle's own sample, as the TestTimings disk lists. A read of timer 1 in the cycle that sets its flag doesn't
    ///  clear it.
    /// </summary>
    /// <param name="read">Whether timer 1 is read, rather than the flag written.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void CpuSamplesTheViasInterruptLate(bool read)
    {
        BbcBus bus = new BbcMachine(new BbcRoms(new byte[BbcRoms.RomSize], new byte[BbcRoms.CharacterRomSize])).Bus;
        bus.Write(0xFE4E, 0x7F);
        bus.Write(0xFE4E, 0xC0);
        bus.Write(0xFE44, 4);
        bus.Write(0xFE45, 0);
        int flagged = -1;
        int sampled = -1;
        for (int cycle = 0; sampled < 0; cycle++)
        {
            cycle.Should().BeLessThan(40);
            bus.SampleInterrupt();
            if (flagged < 0 && bus.InterruptRequested) { flagged = cycle; }
            if (bus.SampledInterrupt) { sampled = cycle; }
            bus.Tick();
        }

        (sampled - flagged).Should().Be(1);
        for (int cycle = 0; cycle < 4; cycle++) { bus.Tick(); }
        if (read) { bus.Read(0xFE44); }
        else { bus.Write(0xFE4D, 0x40); }
        bus.InterruptRequested.Should().BeFalse();
        bus.SampledInterrupt.Should().BeTrue("the CPU sampled IRQ before the access ended");
        bus.SampleInterrupt();
        bus.SampledInterrupt.Should().BeFalse();
    }

    /// <summary>
    ///  A write to the ULA shows from the next half microsecond, in the middle of a 1 MHz character too: the output
    ///  changes at 2 MHz, as the pages of teletext tests found on a Master.
    /// </summary>
    [TestMethod]
    public void UlaChangesTheSecondHalfOfACharacter()
    {
        int[] changes = [Change(0), Change(1), Change(2), Change(3)];
        changes.Should().Equal(changes[0], changes[0] + 8, changes[0] + 16, changes[0] + 24);

        // Finds the first pixel of the new colour when the palette is written some 2 MHz cycles into a character.
        static int Change(int cycles)
        {
            BbcVideo video = new(new byte[0x8000], new byte[960]);
            video.Write(0, 0x88);
            for (int logical = 0; logical < 16; logical++) { video.Write(1, (byte)((logical << 4) | 6)); }
            byte[] registers = [63, 40, 49, 0x24, 38, 0, 32, 34, 0, 7, 0x20, 0, 0x0B, 0];
            for (int register = 0; register < registers.Length; register++)
            {
                video.Crtc.Write(0, (byte)register);
                video.Crtc.Write(1, registers[register]);
            }

            int time = 0;
            void Advance(int count)
            {
                for (int i = 0; i < count; i++) { video.Advance((time++ & 1) != 0); }
            }

            Advance(BbcTiming.CyclesPerFrame * 2);
            while (!video.Crtc.Displayed || (video.Crtc.Address & 7) != 4) { Advance(2); }
            Advance(cycles);
            for (int logical = 0; logical < 16; logical++) { video.Write(1, (byte)((logical << 4) | 5)); }
            Advance(8);
            int changed = MemoryMarshal.Cast<byte, uint>(video.RenderBitmap()).IndexOf(0xFF00FF00);
            changed.Should().BePositive();
            return changed;
        }
    }

    /// <summary>
    ///  With no displayed rows the display enable still goes on for the first half of each of the first line's
    ///  characters, as the CRTC Compendium has it for this chip (18.3.2).
    /// </summary>
    /// <param name="control">The ULA's control register: a 6845 of 1 or 2 MHz.</param>
    /// <param name="width">A character's pixels.</param>
    [TestMethod]
    [DataRow(0x88, 16)]
    [DataRow(0x9C, 8)]
    public void NoRowsShowTheFirstLinesHalfCharacters(int control, int width)
    {
        BbcVideo video = new(new byte[0x8000], new byte[960]);
        video.Write(0, (byte)control);
        for (int logical = 0; logical < 16; logical++) { video.Write(1, (byte)((logical << 4) | 6)); }
        byte scale = (byte)(16 / width);
        byte[] registers =
            [(byte)((64 * scale) - 1), (byte)(40 * scale), (byte)(49 * scale), 0x24, 38, 0, 0, 34, 0, 7, 0x20, 0, 0x0B, 0];

        for (int register = 0; register < registers.Length; register++)
        {
            video.Crtc.Write(0, (byte)register);
            video.Crtc.Write(1, registers[register]);
        }

        for (int cycle = 0; cycle < BbcTiming.CyclesPerFrame * 5 / 2; cycle++) { video.Advance((cycle & 1) != 0); }
        Span<uint> pixels = MemoryMarshal.Cast<byte, uint>(video.RenderBitmap());
        int first = pixels.IndexOfAnyExcept(0xFF000000);
        first.Should().BePositive();
        for (int pixel = 0; pixel < 640; pixel++)
        {
            (pixels[first + pixel] != 0xFF000000).Should().Be(pixel % width < width / 2);
        }

        int below = ((first / BbcVideo.FrameWidth) + 2) * BbcVideo.FrameWidth;
        pixels[below..].IndexOfAnyExcept(0xFF000000).Should().Be(-1);
    }

    /// <summary>
    ///  A skew holds back what the 6845 found at a character: a cursor that moves before its skew is over still shows
    ///  there, and one that comes too late doesn't, while a display that a write ends in the character itself ends there.
    /// </summary>
    [TestMethod]
    public void SkewsHoldBackWhatTheCharacterHad()
    {
        const uint Cursor = 0xFFFFFF00;
        const uint Picture = 0xFF0000FF;

        // The cursor's four characters show on the rows' lines up to the write, or after it: each is two pixel rows.
        Rows(skews: 0x80, cursor: 0x0A, column: 10, register: 15, value: 0xFF, Cursor).Should().Equal(64, 8);
        Rows(skews: 0x80, cursor: 0xFF, column: 11, register: 15, value: 0x0A, Cursor).Should().Equal(64, 8);

        // The line of the write is as short as those after it.
        Rows(skews: 0x10, cursor: 0xFF, column: 10, register: 1, value: 10, Picture).Should().Equal(160, 10);

        // Writes a register in the first row's fourth line, and gives how many pixels of a colour the shortest
        // line with it has, and how many pixel rows have as many.
        static int[] Rows(byte skews, byte cursor, int column, byte register, byte value, uint colour)
        {
            BbcVideo video = new(new byte[0x8000], new byte[960]);
            video.Write(0, 0xE8);
            for (int logical = 0; logical < 16; logical++) { video.Write(1, (byte)((logical << 4) | 6)); }
            byte[] registers = [63, 40, 49, 0x24, 38, 0, 32, 34, skews, 7, 0, 7, 0x0B, 0, 0x0B, cursor];
            for (int index = 0; index < registers.Length; index++) { Write((byte)index, registers[index]); }
            int time = 0;
            Advance(BbcTiming.CyclesPerFrame * 2);
            int address = 0x0B00 + column;
            while (video.Crtc.Address != address || video.Crtc.RowAddress != 3) { Advance(2); }
            Write(register, value);
            while (video.Crtc.RowAddress != 0) { Advance(2); }

            Span<uint> pixels = MemoryMarshal.Cast<byte, uint>(video.RenderBitmap());
            int first = pixels.IndexOfAnyExcept(0xFF000000) / BbcVideo.FrameWidth;
            List<int> widths = [];
            for (int row = first; row < first + 16; row++)
            {
                int width = pixels.Slice(row * BbcVideo.FrameWidth, BbcVideo.FrameWidth).Count(colour);
                if (width != 0) { widths.Add(width); }
            }

            return [widths.Min(), widths.Count(width => width == widths.Min())];

            void Advance(int count)
            {
                for (int i = 0; i < count; i++) { video.Advance((time++ & 1) != 0); }
            }

            void Write(byte index, byte contents)
            {
                video.Crtc.Write(0, index);
                video.Crtc.Write(1, contents);
            }
        }
    }

    // The first column with a lit pixel, scanning the frame.
    private static int LeftmostLit(byte[] frame)
    {
        int width = BbcVideo.FrameWidth;
        int leftmost = int.MaxValue;
        for (int pixel = 0; pixel < frame.Length / 4; pixel++)
        {
            if (frame[(pixel * 4) + 1] > 0x80) { leftmost = Math.Min(leftmost, pixel % width); }
        }

        return leftmost;
    }

    /// <summary>
    ///  SOUND and ENVELOPE reach the SN76489, and the output carries the tone.
    /// </summary>
    [TestMethod]
    public void SoundPlaysTheTone()
    {
        BbcMachine machine = Machine();
        RunToPrompt(machine);
        PeakAudioSink sink = new();
        machine.Audio.Sink = sink;
        Type(machine, "ENVELOPE 1,1,0,0,0,0,0,0,126,0,0,-126,126,126:SOUND 1,1,101,40\r");
        machine.RunFor(TimeSpan.FromSeconds(0.2));
        machine.Audio.Flush();

        // Pitch 101 is the C above middle C, a period of about 239 (4 MHz / 32 / 523 Hz).
        machine.Audio.Chip.Period(2).Should().BeInRange(225, 245);
        machine.Audio.Chip.Attenuation(2).Should().BeLessThan(15);
        sink.Peak.Should().BeGreaterThan(0.05f);
    }

    private static int CountColour(byte[] frame, byte red, byte green, byte blue)
    {
        int count = 0;
        for (int index = 0; index < frame.Length; index += 4)
        {
            if (frame[index] == red && frame[index + 1] == green && frame[index + 2] == blue) { count++; }
        }

        return count;
    }

    /// <summary>
    ///  With DNFS 1.20 in socket 0, the MOS finds it as a service ROM; without a disk controller it says nothing, and
    ///  BASIC still starts.
    /// </summary>
    [TestMethod]
    public void PowerOnWithDnfsFindsTheRom()
    {
        BbcMachine machine = Machine(filingSystem: "dnfs120.rom", diskInterface: false);
        string[] screen = RunToPrompt(machine);
        string text = string.Join('\n', screen);
        screen.Should().Contain(line => line.TrimEnd() == ">", text);

        // The MOS's ROM type table: DNFS, a service ROM, in ROM 12 (the highest copy of socket 0), BASIC in 15.
        machine.Bus.Peek(0x2A1 + 12).Should().Be(0x82);
        machine.Bus.Peek(0x2A1 + 15).Should().Be(0x60);
    }

    /// <summary>
    ///  SHIFT held for SHIFT-BREAK lets go after its time, as a hand does once the operating system has read it; and
    ///  SHIFT LOCK, which no character types, has the keyboard's own code, &amp;8C.
    /// </summary>
    [TestMethod]
    public void ShiftBreakAndShiftLockKeys()
    {
        BbcKeyboard keyboard = new();
        keyboard.HoldShift(3);
        keyboard.IsDown(BbcKey.Shift).Should().BeTrue();
        keyboard.Tick();
        keyboard.Tick();
        keyboard.IsDown(BbcKey.Shift).Should().BeTrue();
        keyboard.Tick();
        keyboard.IsDown(BbcKey.Shift).Should().BeFalse();

        keyboard.Type(0x8C).Should().BeTrue();
        keyboard.Tick();
        keyboard.IsDown(BbcKey.ShiftLock).Should().BeTrue();
        BbcMachine.ShiftBreakCycles.Should().Be(500_000, "half a second of the keyboard's 1 MHz");
    }
}
