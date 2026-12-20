// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using System.Collections.Concurrent;

namespace Retrocore.Tests;

/// <summary>
///  The 64 on its own ROMs: MAME's <c>c64</c> set, unzipped, in <c>RETROCORE_C64_ROMS</c> (a folder holding it as
///  <c>c64</c>) or <c>%USERPROFILE%\Retrocore\c64-roms\extract</c>, else the SDK's byte-identical build.
/// </summary>
[TestClass]
public class C64MachineTests
{
    /// <summary>
    ///  Gets the folder holding each MAME set's chips in a folder named for the set.
    /// </summary>
    internal static string RomRoot => Environment.GetEnvironmentVariable("RETROCORE_C64_ROMS")
        ?? Path.Join(ExternalTestData.Root, "c64-roms", "extract");

    /// <summary>
    ///  Gets the folder of MAME's <c>c64</c> set, which <c>c64p</c> shares.
    /// </summary>
    internal static string RomDirectory => Path.Join(RomRoot, "c64");

    /// <summary>
    ///  Makes a machine at power-on, on the dumps or, without them, the SDK's byte-identical build.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    /// <param name="kernalRevision">The kernal's revision.</param>
    /// <returns>The machine.</returns>
    internal static C64Machine Machine(VicIIModel model = VicIIModel.Mos6567R8, int kernalRevision = 3) =>
        new(Roms(kernalRevision), model);

    /// <summary>
    ///  Gets the 64's ROMs: MAME's <c>c64</c> set, or the SDK's byte-identical build of the chips without it.
    /// </summary>
    /// <param name="kernalRevision">The kernal's revision.</param>
    /// <returns>The ROMs.</returns>
    internal static C64Roms Roms(int kernalRevision = 3)
    {
        string[] chips = ["901226-01.u3", C64Roms.KernalFile(kernalRevision), "901225-01.u5"];
        if (chips.All(file => File.Exists(Path.Join(RomDirectory, file))))
        {
            return C64Roms.LoadFromDirectory(RomDirectory, kernalRevision);
        }

        C64Roms built = s_sdkRoms.GetOrAdd(kernalRevision, static revision => C64SdkModules.BuildRoms(revision));
        return new(built.Basic, built.Kernal, built.Characters);
    }

    private static readonly ConcurrentDictionary<int, C64Roms> s_sdkRoms = new();

    /// <summary>
    ///  The 64, unfinished until phase C2 adds the Datasette and cartridges beside the drives, stays out of the public
    ///  API; the debugger, one of its friends, offers it.
    /// </summary>
    [TestMethod]
    public void UnfinishedMachineIsNotPublic()
    {
        typeof(C64Machine).IsPublic.Should().BeFalse();
        typeof(C64Bus).IsPublic.Should().BeFalse();
        typeof(C64Roms).IsPublic.Should().BeFalse();
        typeof(C64MemoryArea).IsPublic.Should().BeFalse();
    }

    /// <summary>
    ///  Makes a machine whose kernal only loops at <c>$E000</c>, for tests of the hardware that need no ROM dumps.
    /// </summary>
    /// <param name="cia">The CIAs' revision.</param>
    /// <param name="program">Code to run at <c>$E000</c> instead, with the IRQ vector at <c>$E080</c>.</param>
    /// <returns>The machine, reset.</returns>
    internal static C64Machine LoopingMachine(
        Cia6526Revision cia = Cia6526Revision.Mos6526,
        byte[]? program = null)
    {
        byte[] kernal = new byte[0x2000];
        (program ?? [0x4C, 0x00, 0xE0]).CopyTo(kernal, 0);
        kernal[0x80] = 0x4C;
        kernal[0x81] = 0x80;
        kernal[0x82] = 0xE0;
        kernal[0x1FFC] = 0x00;
        kernal[0x1FFD] = 0xE0;
        kernal[0x1FFE] = 0x80;
        kernal[0x1FFF] = 0xE0;
        C64Machine machine = new(new C64Roms(new byte[0x2000], kernal, new byte[0x1000]), cia: cia);
        machine.Reset();
        return machine;
    }

    /// <summary>
    ///  Runs until the screen shows <c>READY.</c>, for up to ten emulated seconds.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The screen.</returns>
    internal static string[] RunToReady(C64Machine machine)
    {
        for (int tenth = 0; tenth < 100; tenth++)
        {
            machine.RunFor(TimeSpan.FromSeconds(0.1));
            string[] screen = machine.ReadTextScreen();
            if (screen.Any(line => line.StartsWith("READY.", StringComparison.Ordinal)))
            {
                return screen;
            }
        }

        return machine.ReadTextScreen();
    }

    /// <summary>
    ///  Types text and waits until the keyboard is done, and half a second more.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text, with carriage returns for RETURN.</param>
    internal static void Type(C64Machine machine, string text)
    {
        foreach (char c in text)
        {
            machine.Keyboard.Type((byte)c).Should().BeTrue($"the 64 has a key for {c}");
        }

        for (int wait = 0; machine.Keyboard.IsTyping; wait++)
        {
            wait.Should().BeLessThan(600, "typing finishes within 30 emulated seconds");
            machine.RunFor(TimeSpan.FromSeconds(0.05));
        }

        machine.RunFor(TimeSpan.FromSeconds(0.5));
    }

    /// <summary>
    ///  Each VIC-II and kernal comes up to BASIC's banner, 38,911 bytes free and <c>READY.</c>.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    /// <param name="kernalRevision">The kernal's revision.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8, 3)]
    [DataRow(VicIIModel.Mos6567R56A, 3)]
    [DataRow(VicIIModel.Mos6569, 3)]
    [DataRow(VicIIModel.Mos6567R8, 2)]
    [DataRow(VicIIModel.Mos6567R8, 1)]
    public void BootsToReady(VicIIModel model, int kernalRevision)
    {
        C64Machine machine = Machine(model, kernalRevision);
        string[] screen = RunToReady(machine);
        string text = string.Join('\n', screen);
        text.Should().Contain("**** COMMODORE 64 BASIC V2 ****");
        text.Should().Contain("64K RAM SYSTEM  38911 BASIC BYTES FREE");
        screen.Should().Contain(line => line.StartsWith("READY.", StringComparison.Ordinal));

        // The kernal's colours: a light blue border, a blue background and light blue text, here through the banner's
        // row, the window's second, whose third dot line is line 61 (the frame's first line is 16 on PAL, 41 on NTSC).
        int banner = 61 - (model == VicIIModel.Mos6569 ? 16 : 41);
        machine.Vic.ScannedColour(0, 0).Should().Be(14);
        Enumerable.Range(32, 320).Select(x => machine.Vic.ScannedColour(x, banner)).Should()
            .Contain(6).And.Contain(14).And.OnlyContain(colour => colour == 6 || colour == 14);
    }

    /// <summary>
    ///  The 901227-02 and -03 kernals time the raster to tell a PAL VIC-II from an NTSC one, and keep the answer in
    ///  <c>$02A6</c>.
    /// </summary>
    /// <param name="model">The VIC-II.</param>
    /// <param name="pal">Whether the kernal should find PAL.</param>
    [TestMethod]
    [DataRow(VicIIModel.Mos6567R8, false)]
    [DataRow(VicIIModel.Mos6567R56A, false)]
    [DataRow(VicIIModel.Mos6569, true)]
    public void KernalFindsTheVideoStandard(VicIIModel model, bool pal)
    {
        C64Machine machine = Machine(model);
        RunToReady(machine);
        machine.Bus.Peek(0x02A6).Should().Be(pal ? (byte)1 : (byte)0);
    }

    /// <summary>
    ///  A line typed at <c>READY.</c> runs: the keyboard's matrix, CIA 1's scan and the jiffy interrupt work.
    /// </summary>
    [TestMethod]
    public void TypedLineRuns()
    {
        C64Machine machine = Machine();
        RunToReady(machine);
        Type(machine, "PRINT 6*7\r");
        machine.ReadTextScreen().Should().Contain(line => line.StartsWith(" 42 ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  The keyboard's matrix is the one the kernal decodes: each key's place in the 64's matrix holds its character
    ///  in the kernal's unshifted table at <c>$EB81</c>.
    /// </summary>
    [TestMethod]
    public void KeyboardMatrixMatchesTheKernalsTable()
    {
        ReadOnlySpan<byte> table = Roms().Kernal.Slice(0xEB81 - 0xE000, 64);
        HashSet<int> places = [];
        foreach (CommodoreKey key in Enum.GetValues<CommodoreKey>())
        {
            int place = CommodoreKeyboard.C64Place(key);
            places.Add(place).Should().BeTrue($"{key} has a place of its own");
            table[place].Should().Be(Petscii(key), $"{key} is at {place}");
        }

        places.Should().HaveCount(64);
    }

    /// <summary>
    ///  At power-on the 6510's port is all inputs, so the pull-ups map BASIC, the I/O and the kernal, and reading
    ///  <c>$01</c> gives the pulled-up bits and the cassette's sense; the kernal then makes bits 0-5 outputs and
    ///  writes <c>$37</c>.
    /// </summary>
    [TestMethod]
    public void ProcessorPortMapsTheRoms()
    {
        C64Machine machine = Machine();
        machine.Bus.Peek(0).Should().Be(0);
        machine.Bus.Peek(1).Should().Be(0x17);
        machine.Bus.Area(0xA000).Should().Be(C64MemoryArea.Basic);
        machine.Bus.Area(0xD000).Should().Be(C64MemoryArea.Vic);
        machine.Bus.Area(0xE000).Should().Be(C64MemoryArea.Kernal);
        RunToReady(machine);
        machine.Bus.Peek(0).Should().Be(0x2F);
        machine.Bus.Peek(1).Should().Be(0x37);

        // With HIRAM and LORAM low, RAM shows everywhere, and a write under a ROM reads back.
        machine.Bus.Write(1, 0x34);
        machine.Bus.Area(0xA000).Should().Be(C64MemoryArea.Ram);
        machine.Bus.Area(0xD000).Should().Be(C64MemoryArea.Ram);
        machine.Bus.Write(0xE123, 0x5A);
        machine.Bus.Peek(0xE123).Should().Be(0x5A);
        machine.Bus.Write(1, 0x33);
        machine.Bus.Area(0xD000).Should().Be(C64MemoryArea.CharacterRom);
        machine.Bus.Write(1, 0x37);
        machine.Bus.Peek(0xE123).Should().Be(
            Roms().Kernal[0x123],
            "the kernal is back over the RAM");
    }

    /// <summary>
    ///  Bits 6 and 7 of the 6510's port, which nothing drives, hold the level they last drove for a while after they
    ///  become inputs, then read 0.
    /// </summary>
    [TestMethod]
    public void UnconnectedPortBitsFade()
    {
        // The kernal's reset writes the port; at READY. it has done with it.
        C64Machine machine = Machine();
        RunToReady(machine);
        machine.Bus.Write(0, 0xEF);
        machine.Bus.Write(1, 0xC7);
        machine.Bus.Write(0, 0x2F);
        (machine.Bus.Peek(1) & 0xC0).Should().Be(0xC0);
        machine.Run(100_000);
        (machine.Bus.Peek(1) & 0xC0).Should().Be(0xC0);
        machine.Run(300_000);
        (machine.Bus.Peek(1) & 0xC0).Should().Be(0);
    }

    /// <summary>
    ///  Bit 3 of the 6510's port, the cassette's write line, which nothing pulls, keeps the level it last drove as an
    ///  input as bits 6 and 7 do, as Lorenz's <c>cpuport</c> has it: high or low, then fading to 0.
    /// </summary>
    [TestMethod]
    public void CassetteWriteBitHoldsItsLevel()
    {
        C64Machine machine = Machine();
        RunToReady(machine);
        machine.Bus.Write(0, 0x2F);
        machine.Bus.Write(1, 0x3F);
        machine.Bus.Write(0, 0x27);
        (machine.Bus.Peek(1) & 0x08).Should().Be(0x08, "bit 3 drove high before it became an input");
        machine.Bus.Write(1, 0x37);
        (machine.Bus.Peek(1) & 0x08).Should().Be(0x08, "a write to an input does not move its pin");
        machine.Run(400_000);
        (machine.Bus.Peek(1) & 0x08).Should().Be(0, "the charge has faded");

        machine.Bus.Write(0, 0x2F);
        machine.Bus.Write(1, 0x37);
        machine.Bus.Write(0, 0x27);
        machine.Bus.Write(1, 0x3F);
        (machine.Bus.Peek(1) & 0x08).Should().Be(0, "bit 3 drove low before it became an input");
    }

    /// <summary>
    ///  On the 64 a key joins its column on CIA 1's port A to its row on port B, read either way; on the VIC-20 the
    ///  same key is at its own place, a column on VIA 2's port B and a row on port A.
    /// </summary>
    [TestMethod]
    public void KeyboardMatrixReadsBothWays()
    {
        CommodoreKeyboard c64 = new(1_000_000, CommodoreKeyboardLayout.C64);
        c64.Set(CommodoreKey.A, pressed: true);
        c64.IsPressed(CommodoreKey.A).Should().BeTrue();
        c64.ReadRows(0xFD).Should().Be(0xFB, "A is column 1, row 2");
        c64.ReadRows(0xFE).Should().Be(0xFF);
        c64.ReadColumns(0xFB).Should().Be(0xFD);
        c64.ReadColumns(0xF7).Should().Be(0xFF);

        CommodoreKeyboard vic20 = new(1_000_000);
        vic20.Set(CommodoreKey.A, pressed: true);
        int place = (int)CommodoreKey.A;
        vic20.ReadRows((byte)~(1 << (place >> 3))).Should().Be((byte)~(1 << (place & 7)));
    }

    /// <summary>
    ///  Bits 6 and 7 of the 6510's port fade on their own: each holds its charge for its own time after it becomes an
    ///  input.
    /// </summary>
    [TestMethod]
    public void PortBitsFadeApart()
    {
        C64Machine machine = Machine();
        RunToReady(machine);
        machine.Bus.Write(0, 0xEF);
        machine.Bus.Write(1, 0xC7);
        machine.Bus.Write(0, 0x6F);
        machine.Run(200_000);
        machine.Bus.Write(0, 0x2F);
        machine.Run(200_000);
        (machine.Bus.Peek(1) & 0xC0).Should().Be(0x40, "bit 7 has faded, bit 6 has not");
        machine.Run(200_000);
        (machine.Bus.Peek(1) & 0xC0).Should().Be(0);
    }

    /// <summary>
    ///  The bus keeps a read made while BA is low, which the processor holds on a bad line, off the I/O: it gets the
    ///  RAM under it, as the PLA selects, and clears no CIA flags. A read once BA is high reaches the CIA.
    /// </summary>
    [TestMethod]
    public void BusKeepsHeldReadsOffTheIo()
    {
        C64Machine machine = Machine();
        RunToReady(machine);
        machine.Cia1.Write(13, 0x7F);
        machine.Cia1.Read(13);
        StepWhile(machine, () => !machine.Vic.BusUnavailable);
        machine.Cia1.Flag = false;
        machine.Bus.Write(1, 0x34);
        byte ram = machine.Bus.Peek(0xDC0D);
        machine.Bus.Write(1, 0x37);
        machine.Bus.Read(0xDC0D).Should().Be(ram, "a held read gets the RAM under the I/O");
        (machine.Cia1.Peek(13) & 0x10).Should().Be(0x10, "and leaves the flag set");
        StepWhile(machine, () => machine.Vic.BusUnavailable);
        (machine.Bus.Read(0xDC0D) & 0x10).Should().Be(0x10);
        (machine.Cia1.Peek(13) & 0x10).Should().Be(0);
        machine.Cia1.Flag = true;
    }

    // Steps cycles while a condition holds, for at most a frame.
    private static void StepWhile(C64Machine machine, Func<bool> condition)
    {
        for (int cycle = 0; condition(); cycle++)
        {
            cycle.Should().BeLessThan(machine.Vic.CyclesPerFrame);
            machine.StepCycle();
        }
    }

    /// <summary>
    ///  The SID at <c>$D400</c>: voice 3's noise read through OSC3 varies, as programs that take random numbers from it
    ///  rely on, and a note played makes sound through the machine's audio.
    /// </summary>
    [TestMethod]
    public void SidPlaysAndGivesNoise()
    {
        C64Machine machine = Machine();
        RunToReady(machine);
        machine.Bus.Write(0xD40E, 0xFF);
        machine.Bus.Write(0xD40F, 0xFF);
        machine.Bus.Write(0xD412, 0x80);
        HashSet<byte> seen = [];
        for (int read = 0; read < 50; read++)
        {
            machine.Run(500);
            seen.Add(machine.Bus.Read(0xD41B));
        }

        seen.Count.Should().BeGreaterThan(30);

        SampleRecorder samples = new();
        ((IAudioSource)machine).Attach(samples);
        machine.Bus.Write(0xD418, 0x0F);
        machine.Bus.Write(0xD400, 0x00);
        machine.Bus.Write(0xD401, 0x10);
        machine.Bus.Write(0xD405, 0x00);
        machine.Bus.Write(0xD406, 0xF0);
        machine.Bus.Write(0xD404, 0x21);
        machine.Run(100_000);
        ((IAudioSource)machine).Flush();
        samples.Spread.Should().BeGreaterThan(0.2f);
    }

    /// <summary>
    ///  The joysticks pull CIA 1's lines low, port 2's stick port A's bits 0-4 and port 1's port B's, up, down, left,
    ///  right and fire, whatever the CIA drives; port 1's fire button pulls the light pen's pin too, even when a
    ///  debugger peeks the port before the cycle that notices the stick.
    /// </summary>
    [TestMethod]
    public void JoysticksPullCiaOnesLines()
    {
        C64Machine machine = LoopingMachine();
        machine.Bus.Write(0xDC02, 0xFF);
        machine.Bus.Write(0xDC03, 0x00);
        machine.Bus.Write(0xDC00, 0xFF);
        machine.Bus.Joystick2 = CommodoreJoystick.Up | CommodoreJoystick.Fire;
        machine.Bus.Joystick1 = CommodoreJoystick.Left | CommodoreJoystick.Right;
        machine.Run(1);
        (machine.Bus.Peek(0xDC00) & 0x1F).Should().Be(0x0E, "up and fire pull PA0 and PA4 low");
        (machine.Bus.Peek(0xDC01) & 0x1F).Should().Be(0x13, "left and right pull PB2 and PB3 low");

        machine.Bus.Joystick1 = CommodoreJoystick.Fire;
        machine.Bus.Peek(0xDC01).Should().Be(0xEF, "fire pulls PB4, the row SPACE is on");
        machine.Run(1);
        machine.Bus.Vic.LightPen.Should().BeFalse("PB4 is the light pen's pin");

        machine.Bus.Joystick1 = CommodoreJoystick.None;
        machine.Bus.Joystick2 = CommodoreJoystick.None;
        machine.Run(1);
        machine.Bus.Peek(0xDC00).Should().Be(0xFF);
        machine.Bus.Peek(0xDC01).Should().Be(0xFF);
        machine.Bus.Vic.LightPen.Should().BeTrue();
    }

    /// <summary>
    ///  Port 2's stick, on the keyboard's columns, reads through port B as the keys it meets: with no column driven, R
    ///  (column 2, row 1) held reads nothing, until the stick pushed left pulls column 2 low and R's row with it.
    /// </summary>
    [TestMethod]
    public void PortTwosStickReadsAsTheKeysOfItsColumn()
    {
        C64Machine machine = LoopingMachine();
        machine.Bus.Write(0xDC02, 0xFF);
        machine.Bus.Write(0xDC03, 0x00);
        machine.Bus.Write(0xDC00, 0xFF);
        machine.Bus.Keyboard.Set(CommodoreKey.R, pressed: true);
        machine.Run(1);
        machine.Bus.Peek(0xDC01).Should().Be(0xFF, "no column is driven");

        machine.Bus.Joystick2 = CommodoreJoystick.Left;
        machine.Run(1);
        machine.Bus.Peek(0xDC01).Should().Be(0xFD, "the stick pulls column 2, and R pulls row 1 with it");
        machine.Bus.Peek(0xDC00).Should().Be(0xFB);
    }

    /// <summary>
    ///  Port 1's stick, on the keyboard's rows, reads through port A as the keys it meets, even with port B driven
    ///  high: R (column 2, row 1) held, the stick pushed down (PB1) pulls R's column low.
    /// </summary>
    [TestMethod]
    public void PortOnesStickReadsAsTheKeysOfItsRow()
    {
        C64Machine machine = LoopingMachine();
        machine.Bus.Write(0xDC02, 0x00);
        machine.Bus.Write(0xDC03, 0xFF);
        machine.Bus.Write(0xDC01, 0xFF);
        machine.Bus.Keyboard.Set(CommodoreKey.R, pressed: true);
        machine.Run(1);
        machine.Bus.Peek(0xDC00).Should().Be(0xFF, "no row is driven");

        machine.Bus.Joystick1 = CommodoreJoystick.Down;
        machine.Run(1);
        machine.Bus.Peek(0xDC00).Should().Be(0xFB, "the stick pulls row 1, and R pulls column 2 with it");
        machine.Bus.Peek(0xDC01).Should().Be(0xFD, "the stick wins over the CIA driving PB1 high");
    }

    /// <summary>
    ///  The SID reads the paddles of the control port CIA 1's PA6 and PA7 pins choose: PA6 high port 1, PA7 high port
    ///  2, both the lower of each pair, neither <c>$FF</c>; they reach the SID as it reads them, not on a debugger's read.
    /// </summary>
    /// <param name="select">What CIA 1's port A drives.</param>
    /// <param name="x">POTX's expected reading.</param>
    /// <param name="y">POTY's expected reading.</param>
    [TestMethod]
    [DataRow(0x40, 40, 70)]
    [DataRow(0x80, 60, 50)]
    [DataRow(0xC0, 40, 50)]
    [DataRow(0x00, 0xFF, 0xFF)]
    public void PaddlesComeThroughTheChosenPort(int select, int x, int y)
    {
        C64Machine machine = Machine();
        RunToReady(machine);

        // The kernal's keyboard scan writes port A each jiffy; with its interrupt masked, port A stays as written.
        machine.Bus.Write(0xDC0D, 0x7F);
        machine.Bus.Write(0xDC02, 0xFF);
        machine.Bus.Write(0xDC00, (byte)select);
        machine.Bus.Paddles[0] = 40;
        machine.Bus.Paddles[1] = 70;
        machine.Bus.Paddles[2] = 60;
        machine.Bus.Paddles[3] = 50;
        machine.Bus.Peek(0xDC00);
        machine.Sid.PaddleX.Should().Be(0xFF, "a debugger's read does not route the paddles");
        machine.Run(1024);
        machine.Bus.Peek(0xD419).Should().Be((byte)x);
        machine.Bus.Peek(0xD41A).Should().Be((byte)y);
    }

    /// <summary>
    ///  Writing CIA 1 and CIA 2 registers refreshes keyboard matrix and IEC serial line inputs immediately, even when
    ///  interleaved with VIC-II, SID, and Colour RAM writes.
    /// </summary>
    [TestMethod]
    public void CiaPortWritesRefreshKeyboardAndSerialInputsImmediately()
    {
        C64Machine machine = LoopingMachine();
        machine.Bus.Keyboard.Set(CommodoreKey.R, pressed: true);

        // Interleave VIC, SID, and Colour RAM writes before selecting CIA 1 column 2 (R is column 2, row 1).
        machine.Bus.Write(0xD020, 0x06);
        machine.Bus.Write(0xD400, 0x10);
        machine.Bus.Write(0xD800, 0x01);
        machine.Bus.Write(0xDC02, 0xFF);
        machine.Bus.Write(0xDC03, 0x00);
        machine.Bus.Write(0xDC00, 0xFB);
        machine.Bus.Cia1.PortBInput.Should().Be(0xFD, "CIA 1 write refreshes keyboard row inputs immediately");

        machine.Bus.Write(0xDC00, 0xFF);
        machine.Bus.Cia1.PortBInput.Should().Be(0xFF, "deselecting the column releases the row immediately");

        // CIA 2 PA5=1 pulls IEC DATA low -> reflected back on PA7 as 0 (and 0x80 when PA5=0 releases DATA high).
        machine.Bus.Write(0xDD02, 0x3F);
        machine.Bus.Write(0xDD00, 0x20);
        (machine.Bus.Cia2.PortAInput & 0x80).Should().Be(0, "CIA 2 write updates IEC serial lines immediately");
        machine.Bus.Write(0xDD00, 0x00);
        (machine.Bus.Cia2.PortAInput & 0x80).Should().Be(0x80);
    }

    // The kernal's unshifted PETSCII for each key.
    private static byte Petscii(CommodoreKey key) => key switch
    {
        _ when key.ToString().StartsWith("Digit", StringComparison.Ordinal) => (byte)key.ToString()[^1],
        CommodoreKey.Delete => 0x14,
        CommodoreKey.Return => 0x0D,
        CommodoreKey.CursorRight => 0x1D,
        CommodoreKey.CursorDown => 0x11,
        CommodoreKey.F1 => 0x85,
        CommodoreKey.F3 => 0x86,
        CommodoreKey.F5 => 0x87,
        CommodoreKey.F7 => 0x88,
        CommodoreKey.LeftShift or CommodoreKey.RightShift => 0x01,
        CommodoreKey.Commodore => 0x02,
        CommodoreKey.Stop => 0x03,
        CommodoreKey.Control => 0x04,
        CommodoreKey.Home => 0x13,
        CommodoreKey.Plus => (byte)'+',
        CommodoreKey.Minus => (byte)'-',
        CommodoreKey.Pound => 0x5C,
        CommodoreKey.Asterisk => (byte)'*',
        CommodoreKey.Equals => (byte)'=',
        CommodoreKey.At => (byte)'@',
        CommodoreKey.Colon => (byte)':',
        CommodoreKey.Semicolon => (byte)';',
        CommodoreKey.Comma => (byte)',',
        CommodoreKey.Period => (byte)'.',
        CommodoreKey.Slash => (byte)'/',
        CommodoreKey.UpArrow => 0x5E,
        CommodoreKey.LeftArrow => 0x5F,
        CommodoreKey.Space => (byte)' ',
        _ => (byte)key.ToString()[0]
    };
}
