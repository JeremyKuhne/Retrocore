// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Kaypro;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The Kaypro II and 4 from the SDK's ROM sources: they assemble byte-identically to the chips, the ROM asks for a disk,
///  and CP/M and MBASIC run from their disks.
/// </summary>
/// <remarks>
///  <para>
///   The chip dumps and disks are in <c>RETROCORE_KAYPRO</c>, or the dumps in <c>%USERPROFILE%\Retrocore\kaypro</c> and
///   the disks in <c>kaypro</c> of <see cref="TestMedia"/>:
///   <c>81-149c.rom</c>, <c>81-146a.bin</c>, <c>cpm22-rom149.img</c> (Kaypro II CP/M 2.2) and <c>MBasic.img</c>, and
///   the Kaypro 4's <c>81-232.rom</c> and <c>kaypro4-cpm22.img</c>. The tests that need them are inconclusive without
///   them.
///  </para>
/// </remarks>
[TestClass]
public sealed class KayproTests
{
    private const string MonitorHash = "5231E5DD0F6FB64A8EC50951269C248E00875906E391D044918E212D14B08F55";
    private const string Kaypro4MonitorHash = "0F72F1CECB5A66F7D623156A69C0EA4036E47EB4DF8E8FA165C0E95BD45067A0";
    private const string MbasicHash = "29D957FC6899C24F6296A1662A27ECA545D85EE3F7D70D2794C9D045D92FF157";
    private const string CharacterGeneratorHash = "CDE431C9E506EDF11261F7E7D52FD60B1A43FE2D9EA0D3E06F271D4CAB4884FA";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Kaypro");

    /// <summary>
    ///  Gets the path of a Kaypro disk.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>Its path, which may not be a file.</returns>
    internal static string ExternalFile(string name) => TestMedia.PathIn("RETROCORE_KAYPRO", "kaypro", name);

    /// <summary>
    ///  The monitor ROM's and character generator's sources assemble to the chips' bytes.
    /// </summary>
    [TestMethod]
    public void SourcesMatchTheRoms()
    {
        Hash(KayproSdkModules.AssembleMonitor(Path.Join(Inputs, KayproSdkModules.MonitorSource))).Should().Be(MonitorHash);
        Hash(KayproSdkModules.AssembleMonitor(Path.Join(Inputs, KayproSdkModules.MonitorSource), KayproModel.Kaypro4))
            .Should().Be(Kaypro4MonitorHash);

        Hash(KayproSdkModules.AssembleCharacterGenerator(Path.Join(Inputs, KayproSdkModules.CharacterGeneratorSource)))
            .Should().Be(CharacterGeneratorHash);
    }

    /// <summary>
    ///  MBASIC's source assembles to MBASIC.COM's bytes, and with the disk present, to the file on it.
    /// </summary>
    [TestMethod]
    public void MbasicSourceMatchesMbasicCom()
    {
        AssemblyResult result = KayproSdkModules.AssembleMbasic(Path.Join(Inputs, KayproSdkModules.MbasicSource));
        result.Sections[0].Bytes.Length.Should().Be(KayproSdkModules.MbasicSize);
        Hash(result).Should().Be(MbasicHash);
        string disk = ExternalFile("MBasic.img");
        if (!File.Exists(disk)) { return; }
        byte[] file = MbasicOracleTests.ReadFile(disk, "MBASIC.COM");
        result.Sections[0].Bytes.Span.CommonPrefixLength(file).Should().Be(file.Length);
    }

    /// <summary>
    ///  The debugger's MBASIC hooks keep Microsoft's names after the interpreter and the statements are renamed.
    /// </summary>
    [TestMethod]
    public void MbasicDebugHooksKeepMicrosoftNames()
    {
        AssemblyResult result = KayproSdkModules.AssembleMbasic(Path.Join(Inputs, KayproSdkModules.MbasicSource));
        IReadOnlyDictionary<string, long> names = result.SymbolsWithHistoricalNames;
        names["NEWSTT"].Should().Be(result.Symbols["NextStatement"]);
        names["GONE"].Should().Be(result.Symbols["ExecuteStatement"]);
        names["READY"].Should().Be(result.Symbols["ReadyForCommand"]);
        names["ERROR"].Should().Be(result.Symbols["ReportError"]);
        names["ST_RUN"].Should().Be(result.Symbols["RunStatement"]);
        BasicRom.From(
            names,
            "READY",
            run: "ST_RUN",
            resume: "ST_CONT",
            [("CONSTP", "STOP"), ("STPEND", "STOP"), ("ENDCON", "ENDCON")])
            .Should().NotBeNull();
    }

    /// <summary>
    ///  With the dumps present, each source is byte for byte its chip.
    /// </summary>
    /// <param name="source">The source's file name.</param>
    /// <param name="dump">The chip dump's file name.</param>
    [TestMethod]
    [DataRow(KayproSdkModules.MonitorSource, "81-149c.rom")]
    [DataRow(KayproSdkModules.MonitorSource, "81-232.rom")]
    [DataRow(KayproSdkModules.CharacterGeneratorSource, "81-146a.bin")]
    public void SourcesMatchTheDumps(string source, string dump)
    {
        string path = ExternalTestData.RomPath("RETROCORE_KAYPRO", "kaypro", dump);
        if (!File.Exists(path)) { Assert.Inconclusive($"Set RETROCORE_KAYPRO to the Kaypro dumps ({dump})."); }
        AssemblyResult result = source == KayproSdkModules.MonitorSource
            ? KayproSdkModules.AssembleMonitor(
                Path.Join(Inputs, source),
                dump == "81-232.rom" ? KayproModel.Kaypro4 : KayproModel.KayproII)
            : KayproSdkModules.AssembleCharacterGenerator(Path.Join(Inputs, source));

        byte[] chip = File.ReadAllBytes(path);
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        built.CommonPrefixLength(chip).Should().Be(chip.Length, "the source should assemble to the chip");
        built.Length.Should().Be(chip.Length);
    }

    /// <summary>
    ///  With no disk, the ROM signs on and asks for one.
    /// </summary>
    [TestMethod]
    public void AsksForADiskette()
    {
        KayproMachine machine = Create();
        machine.Reset();
        RunUntil(machine, "Please place your diskette into Drive A", seconds: 3);
        Screen(machine).Should().Contain("*    KAYPRO II    *");
    }

    /// <summary>
    ///  A reset after CP/M has banked the ROM out starts the ROM again: the system PIO resets, so the latch CP/M left
    ///  doesn't drive the port while the ROM sets the PIO up.
    /// </summary>
    [TestMethod]
    public void ResetAfterCpmBanksTheRomIn()
    {
        KayproMachine machine = Create();
        machine.Reset();

        // As CP/M has the system port: bit control mode, bits 2 and 3 inputs, and the ROM out with drive A selected.
        machine.Bus.Out(0x1D, 0xCF);
        machine.Bus.Out(0x1D, 0x0C);
        machine.Bus.Out(0x1C, 0x01);
        machine.Bus.RomBanked.Should().BeFalse();

        machine.Reset();
        machine.Bus.RomBanked.Should().BeTrue();
        RunUntil(machine, "Please place your diskette into Drive A", seconds: 3);
    }

    /// <summary>
    ///  A Ctrl+C drops the keys still queued, such as the rest of a paste, and the one the SIO holds unread, and is
    ///  the next key the program reads.
    /// </summary>
    [TestMethod]
    public void CtrlCDropsQueuedKeys()
    {
        KayproMachine machine = Create();
        Type(machine, "DIR A:");

        // The first key reaches the SIO, unread; Ctrl+C takes its place too.
        machine.Bus.Tick();
        machine.Bus.Keyboard.Type(0x03);
        machine.Bus.Keyboard.IsTyping.Should().BeTrue();

        // The ROM isn't reading the keyboard yet, so take the codes from the SIO as a program would.
        List<byte> read = [];
        for (int tick = 0; tick < 100_000 && machine.Bus.Keyboard.IsTyping; tick++)
        {
            machine.Bus.Tick();
            if ((machine.Bus.In(0x07) & 1) != 0) { read.Add(machine.Bus.In(0x05)); }
        }

        read.Should().Equal([0x03]);
    }

    /// <summary>
    ///  The keyboard's sounds are 450 Hz tones as long as its 8048's program makes them, for the command's lowest bit.
    /// </summary>
    /// <param name="command">The byte sent to the keyboard.</param>
    /// <param name="halfCycles">The half cycles of the sound, 900 a second.</param>
    [TestMethod]
    [DataRow(0x04, 255)]
    [DataRow(0x44, 255)]
    [DataRow(0x02, 99)]
    [DataRow(0x06, 99)]
    [DataRow(0x01, 0)]
    [DataRow(0x05, 0)]
    [DataRow(0x08, 0)]
    [DataRow(0x00, 0)]
    public void KeyboardSounds(int command, int halfCycles)
    {
        KayproMachine machine = Create();
        machine.Bus.Out(0x05, (byte)command);
        int length = 0;
        while (machine.Bus.Keyboard.Speaker.IsSounding)
        {
            machine.Bus.Tick();
            length++;
        }

        length.Should().BeCloseTo(halfCycles * (KayproTiming.ClockHertz / 900), (uint)halfCycles);

        // The square wave crosses zero between its half cycles.
        CollectingAudioSink sink = new();
        ((IAudioSource)machine).Attach(sink);
        machine.Bus.Out(0x05, (byte)command);
        for (int tick = 0; tick < length; tick++) { machine.Bus.Tick(); }
        ((IAudioSource)machine).Flush();
        float[] left = [.. sink.Samples.ToArray().Where((_, index) => index % 2 == 0)];
        left.Skip(1).Zip(left).Count(pair => pair.First * pair.Second < 0).Should().Be(Math.Max(0, halfCycles - 1));
    }

    /// <summary>
    ///  A key clicks as its code goes to the program, unless a command with bit 3 set has turned clicks off; one with
    ///  bits 0-4 clear turns them on again.
    /// </summary>
    [TestMethod]
    public void KeysClick()
    {
        KayproMachine machine = Create();
        Clicks().Should().BeTrue();
        machine.Bus.Out(0x05, 0x08);
        Clicks().Should().BeFalse();
        machine.Bus.Out(0x05, 0x20);
        Clicks().Should().BeTrue();

        // The bell goes on under a key, for all its 283 ms.
        machine.Bus.Out(0x05, KayproKeyboard.BellCode);
        Type(machine, "A");
        for (int tick = 0; tick < KayproTiming.CyclesPerMillisecond * 280; tick++) { machine.Bus.Tick(); }
        machine.Bus.Keyboard.Speaker.IsSounding.Should().BeTrue();

        bool Clicks()
        {
            Type(machine, "A");
            for (int tick = 0; tick < KayproTiming.CyclesPerMillisecond * 5; tick++) { machine.Bus.Tick(); }
            bool sounding = machine.Bus.Keyboard.Speaker.IsSounding;
            machine.Bus.In(0x05).Should().Be((byte)'A');
            for (int tick = 0; tick < KayproTiming.CyclesPerMillisecond * 40; tick++) { machine.Bus.Tick(); }
            machine.Bus.Keyboard.Speaker.IsSounding.Should().BeFalse("a click is 10 ms");
            return sounding;
        }
    }

    /// <summary>
    ///  A Ctrl+C that takes the place of a code the SIO holds unread clicks as any key does.
    /// </summary>
    [TestMethod]
    public void CtrlCClicks()
    {
        KayproMachine machine = Create();
        Type(machine, "A");
        for (int tick = 0; tick < KayproTiming.CyclesPerMillisecond * 40; tick++) { machine.Bus.Tick(); }
        machine.Bus.Keyboard.Speaker.IsSounding.Should().BeFalse();
        machine.Bus.Keyboard.Type(0x03);
        machine.Bus.Keyboard.Speaker.IsSounding.Should().BeTrue();
    }

    /// <summary>
    ///  Codes pasted faster than the keyboard could send them click no more often than its 30 characters a second.
    /// </summary>
    [TestMethod]
    public void PastedKeysClickAtTheKeyboardsRate()
    {
        KayproMachine machine = Create();
        Type(machine, new string('A', 100));
        int clicks = 0;
        bool sounding = false;
        for (int tick = 0; tick < KayproTiming.CyclesPerMillisecond * 100; tick++)
        {
            machine.Bus.Tick();
            if (tick % KayproTiming.CyclesPerMillisecond == 0) { machine.Bus.In(0x05); }
            bool now = machine.Bus.Keyboard.Speaker.IsSounding;
            if (now && !sounding) { clicks++; }
            sounding = now;
        }

        clicks.Should().Be(3);
    }

    /// <summary>
    ///  The keyboard answers a command with bit 4 set with <c>$AA</c>.
    /// </summary>
    [TestMethod]
    public void KeyboardAnswers()
    {
        KayproMachine machine = Create();
        machine.Bus.Out(0x05, 0x10);
        machine.Bus.Tick();
        machine.Bus.In(0x05).Should().Be(KayproKeyboard.Reply);
    }

    /// <summary>
    ///  The ROM's console handles its cursor addressing, clearing and scrolling as CP/M's programs use them.
    /// </summary>
    [TestMethod]
    public void VideoOutScrollsAndAddressesTheCursor()
    {
        KayproMachine machine = Create();
        machine.Reset();

        // CALL VIDEO_OUT for each character, from a little program in RAM above the ROM's bank.
        // Clear the screen, show 30 lines so it scrolls, then move to line 5, column 16 and show AT.
        string text = "\x1A" + string.Concat(Enumerable.Range(0, 30).Select(line => $"LINE {line}\r\n")) + "\u001B=%0AT";
        Print(machine, text);
        string screen = Screen(machine);
        screen.Should().Contain("LINE 29");
        screen.Should().NotContain("LINE 5\n");
        Row(machine, 5).Should().Be("LINE 12         AT_", "the cursor, a blinking underline, follows");
    }

    /// <summary>
    ///  CP/M boots from its Kaypro II system disk, and DIR lists it.
    /// </summary>
    [TestMethod]
    public void BootsCpm()
    {
        KayproMachine machine = Boot("cpm22-rom149.img");
        RunUntil(machine, "A>", seconds: 10, disk: MediaSpeed.Normal);
        Screen(machine).Should().Contain("KAYPRO II 64k CP/M vers 2.2");
        Type(machine, "DIR\r");
        RunUntil(machine, "PIP", seconds: 10, disk: MediaSpeed.Normal);
        RunUntil(machine, "\nA>_", seconds: 10, disk: MediaSpeed.Normal);
        CpmVolumeTests.ListsWhatDirDoes(Screen(machine), File.ReadAllBytes(ExternalFile("cpm22-rom149.img")), "img");
    }

    /// <summary>
    ///  A Kaypro 4 signs on without its number.
    /// </summary>
    [TestMethod]
    public void Kaypro4AsksForADiskette()
    {
        KayproMachine machine = Create(KayproModel.Kaypro4);
        machine.Reset();
        RunUntil(machine, "Please place your diskette into Drive A", seconds: 3);
        Screen(machine).Should().Contain("*     KAYPRO      *");
        machine.Drives.Should().OnlyContain(drive => drive.Info.Sides == 2);
    }

    /// <summary>
    ///  A Kaypro 4 boots its double-sided CP/M disk, and DIR lists it.
    /// </summary>
    [TestMethod]
    public void Kaypro4BootsCpm()
    {
        const string image = "kaypro4-cpm22.img";
        KayproMachine machine = Boot(KayproModel.Kaypro4, image);
        RunUntil(machine, "A>", seconds: 15, disk: MediaSpeed.Normal);
        Screen(machine).Should().Contain("KAYPRO IV 64k CP/M vers 2.2");
        Type(machine, "DIR\r");
        RunUntil(machine, "SWEEP", seconds: 15, disk: MediaSpeed.Normal);
        RunUntil(machine, "\nA>_", seconds: 15, disk: MediaSpeed.Normal);
        CpmVolumeTests.ListsWhatDirDoes(Screen(machine), File.ReadAllBytes(ExternalFile(image)), "img");
    }

    /// <summary>
    ///  A Kaypro 4 writes both sides of a disk in drive B: CP/M's SAVE puts there what is in memory.
    /// </summary>
    [TestMethod]
    public void Kaypro4WritesBothSides()
    {
        const int Pages = 140;
        KayproMachine machine = Boot(KayproModel.Kaypro4, "kaypro4-cpm22.img");
        byte[] blank = new byte[KayproFormat.DoubleSidedLength];
        blank.AsSpan().Fill(0xE5);
        machine.Drives[1].Insert(KayproFormat.Read(blank), "blank", "IMG");
        RunUntil(machine, "A>", seconds: 15);
        byte[] saved = new byte[Pages * 256];
        new Random(4).NextBytes(saved);
        for (int index = 0; index < saved.Length; index++)
        {
            machine.Bus.PokeRam((ushort)(0x0100 + index), saved[index]);
        }

        Type(machine, $"SAVE {Pages} B:PAGES.BIN\r");
        RunUntil(machine, "PAGES.BIN\nA>_", seconds: 120);
        FloppyDisk disk = machine.Drives[1].Disk ?? throw new AssertFailedException("Drive B is empty.");
        CpmVolume.Read(KayproFormat.Encode(disk).Bytes).Read("PAGES.BIN").Should().Equal(saved);
    }

    /// <summary>
    ///  A Kaypro 4 takes a Kaypro II's disk in drive B beside its own in A, and goes back and forth between them.
    /// </summary>
    [TestMethod]
    public void Kaypro4ReadsKayproIIDisks()
    {
        KayproMachine machine = Boot(KayproModel.Kaypro4, "kaypro4-cpm22.img", "MBasic.img");
        RunUntil(machine, "A>", seconds: 15);
        Type(machine, "B:MBASIC\r");
        RunUntil(machine, "Ok", seconds: 20);
        Type(machine, "FILES \"A:*.BAS\"\r");
        RunUntil(machine, "DPLAY   .BAS\nOk", seconds: 40);
        Type(machine, "FILES \"B:MBASIC.*\"\r");
        RunUntil(machine, "MBASIC  .COM\nOk", seconds: 40);
        Type(machine, "SYSTEM\r");
        RunUntil(machine, "Warm Boot", seconds: 20);
        RunUntil(machine, "A>_", seconds: 20);
    }

    /// <summary>
    ///  A launch's <c>model</c> chooses the machine, its ROM and its name.
    /// </summary>
    /// <param name="model">The option, or null for none.</param>
    /// <param name="name">The machine's name.</param>
    /// <param name="rom">The ROM's hash.</param>
    [TestMethod]
    [DataRow(null, "Kaypro II", MonitorHash)]
    [DataRow("2", "Kaypro II", MonitorHash)]
    [DataRow("4", "Kaypro 4", Kaypro4MonitorHash)]
    public void LaunchChoosesTheModel(string? model, string name, string rom)
    {
        KayproDebugTarget target = KayproDebugTarget.Launch(new() { ["roms"] = "sdk", ["model"] = model });
        target.MachineState()["model"]?.GetValue<string>().Should().Be(name);
        target.Hardware()[0].Name.Should().Be(name);
        Convert.ToHexString(SHA256.HashData(target.MonitorImage)).Should().Be(rom);
        target.Peek(0x0FFF).Should().Be(name == "Kaypro 4" ? (byte)0xFF : (byte)0);
    }

    /// <summary>
    ///  A launch refuses a model there is not.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesAnotherModel()
    {
        Action launch = () => KayproDebugTarget.Launch(new() { ["roms"] = "sdk", ["model"] = "10" });
        launch.Should().Throw<ArgumentException>().WithMessage("*model must be 2 or 4*");
    }

    /// <summary>
    ///  The system port's bit 2 selects the side on a Kaypro 4 and nothing on a Kaypro II.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="sector">The sector the controller finds with the bit set.</param>
    [TestMethod]
    [DataRow(KayproModel.KayproII, 0)]
    [DataRow(KayproModel.Kaypro4, 10)]
    public void SystemPortSelectsTheSide(KayproModel model, int sector)
    {
        KayproMachine machine = Create(model);
        machine.Reset();
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadKaypro(new byte[KayproFormat.DoubleSidedLength], ".img");
        machine.Drives[0].Insert(disk, "test", format);
        machine.Bus.Out(0x1D, 0xCF);
        machine.Bus.Out(0x1D, 0x08);
        machine.Bus.Out(0x1C, 0x05);

        // JR to itself, so that the ROM leaves the controller alone.
        machine.Bus.PokeRam(0x8000, 0x18);
        machine.Bus.PokeRam(0x8001, 0xFE);
        new KayproDebugTarget(machine).ProgramCounter = 0x8000;
        NotFound(sector).Should().BeFalse();
        NotFound(10 - sector).Should().BeTrue();

        // Whether the controller finds no sector of a number to read.
        bool NotFound(int number)
        {
            machine.Bus.Out(0x12, (byte)number);
            machine.Bus.Out(0x10, 0x88);
            machine.Run(KayproTiming.ClockHertz * 2);
            return (machine.Bus.In(0x10) & 0x10) != 0;
        }
    }

    /// <summary>
    ///  Each Kaypro drive unpaces during a real controller command and stops unpacing when it ends.
    /// </summary>
    /// <param name="drive">The drive, A or B.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    public void MediaSpeedTracksEachDrive(int drive)
    {
        KayproMachine machine = Create();
        MediaSpeedPolicy speed = new(new KayproDebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        speed.HasDisk.Should().BeTrue();
        speed.Accelerated.Should().BeFalse();

        (FloppyDisk disk, string format) = Trs80DiskImage.ReadKaypro(new byte[KayproFormat.SingleSidedLength], ".img");
        machine.Drives[drive].Insert(disk, "test", format);
        machine.Bus.Out(0x1D, 0xCF);
        machine.Bus.Out(0x1D, 0x0C);
        machine.Bus.Out(0x1C, (byte)(1 << drive));
        machine.Bus.Out(0x12, 1);
        machine.Bus.Out(0x10, 0x80);
        speed.Active(tape: false).Should().BeSameAs(machine.Drives[drive]);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Out(0x10, 0xD0);
        speed.Active(tape: false).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  MBASIC loads from its disk on drive B and runs a program.
    /// </summary>
    [TestMethod]
    public void RunsMbasic()
    {
        KayproMachine machine = Boot("cpm22-rom149.img", "MBasic.img");
        RunUntil(machine, "A>", seconds: 10);
        Type(machine, "B:MBASIC\r");
        RunUntil(machine, "Ok", seconds: 20);
        Screen(machine).Should().Contain("BASIC-80 Rev. 5.21");
        Type(machine, "10 FOR I=1 TO 3:PRINT I*I;:NEXT\rRUN\r");
        RunUntil(machine, " 1  4  9", seconds: 10);
    }

    /// <summary>
    ///  CP/M's PIP reads a text the host sends the serial port, up to its <c>^Z</c>.
    /// </summary>
    [TestMethod]
    public void PipReadsTheSerialPort()
    {
        KayproMachine machine = Boot("cpm22-rom149.img");
        RunUntil(machine, "A>", seconds: 10);
        machine.Bus.SerialPort.Sender.Send("SENT BY THE HOST\r\n\x1A"u8);
        Type(machine, "PIP CON:=RDR:\r");
        RunUntil(machine, "SENT BY THE HOST", seconds: 10);
        RunUntil(machine, "\nA>_", seconds: 10);
        machine.Bus.SerialPort.Sender.Pending.Should().Be(0);
    }

    /// <summary>
    ///  The serial port takes the host's characters at the rate and in the format the program sets, each once the last
    ///  has been read, and none while its receiver is off.
    /// </summary>
    /// <param name="rate">The baud rate's code.</param>
    /// <param name="format">The SIO's write register 4: the clock divider, stop bits and parity.</param>
    /// <param name="receiver">Its write register 3: the data bits, and the receiver on.</param>
    /// <param name="cycles">The T-states a character takes.</param>
    /// <param name="read">What the program reads for a <c>$41</c>.</param>
    [TestMethod]
    [DataRow(0x05, 0x44, 0xE1, 83_333, 0x41, DisplayName = "300 baud, 8N1, as the ROM sets it")]
    [DataRow(0x0F, 0x44, 0xC1, 1_302, 0x41, DisplayName = "19,200 baud, 8N1")]
    [DataRow(0x0E, 0x47, 0x41, 2_604, 0x41, DisplayName = "9,600 baud, 7E1")]
    [DataRow(0x0E, 0x45, 0x41, 2_604, 0xC1, DisplayName = "9,600 baud, 7O1")]
    [DataRow(0x0E, 0x45, 0x81, 2_343, 0x81, DisplayName = "9,600 baud, 6O1, bit 6 the parity")]
    [DataRow(0x0E, 0x47, 0xC1, 2_864, 0x41, DisplayName = "9,600 baud, 8E1")]
    [DataRow(0x0E, 0x4C, 0x41, 2_604, 0xC1, DisplayName = "9,600 baud, 7N2")]
    [DataRow(0x03, 0x88, 0x01, 278_810, 0xE1, DisplayName = "134.5 baud, 5N1½, divided by 32")]
    public void SerialPortReceives(int rate, int format, int receiver, int cycles, int read)
    {
        KayproBus bus = Create().Bus;
        bus.Serial.Input.Should().BeSameAs(bus.SerialPort.Sender);
        bus.Out(0x00, (byte)rate);
        bus.SerialPort.Sender.Send("AA"u8);
        Run(cycles * 2);
        bus.SerialPort.Sender.Pending.Should().Be(2, "the receiver is off");

        foreach (int value in (int[])[0x04, format, 0x03, receiver]) { bus.Out(0x06, (byte)value); }
        Run(1);
        bus.SerialPort.Sender.Pending.Should().Be(1);
        Run(cycles * 2);
        bus.SerialPort.Sender.Pending.Should().Be(1, "the first has not been read");
        (bus.In(0x06) & 0x01).Should().Be(1);
        bus.In(0x04).Should().Be((byte)read);
        (bus.In(0x06) & 0x01).Should().Be(0);

        Run(1);
        bus.In(0x04).Should().Be((byte)read);
        bus.SerialPort.Sender.Pending.Should().Be(0);

        // With each read at once, one follows another by a character's time.
        bus.SerialPort.Sender.Send("AA"u8);
        Run(cycles + 1);
        bus.SerialPort.Sender.Pending.Should().Be(1);
        bus.In(0x04);
        Run(cycles - 2);
        bus.SerialPort.Sender.Pending.Should().Be(1);
        Run(2);
        bus.SerialPort.Sender.Pending.Should().Be(0);

        void Run(int ticks)
        {
            for (int tick = 0; tick < ticks; tick++) { bus.Tick(); }
        }
    }

    /// <summary>
    ///  A raw image reads as forty tracks of ten 512-byte sectors and writes back the same.
    /// </summary>
    [TestMethod]
    public void RawImagesRoundTrip()
    {
        byte[] image = new byte[KayproFormat.SingleSidedLength];
        Random.Shared.NextBytes(image);
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadKaypro(image, ".img");
        format.Should().Be("IMG");
        disk.Track(39, 0).Should().HaveCount(10);
        disk.Track(0, 0)[0].Sector.Should().Be(0);
        EncodedImage encoded = KayproFormat.Encode(disk);
        encoded.Losses.Should().BeEmpty();
        encoded.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  A Kaypro 4's image has side 1's sectors 10-19 after each cylinder's side 0, and their IDs say side 0.
    /// </summary>
    [TestMethod]
    public void DoubleSidedImagesRoundTrip()
    {
        byte[] image = new byte[KayproFormat.DoubleSidedLength];
        Random.Shared.NextBytes(image);
        FloppyDisk disk = KayproFormat.Read(image);
        FloppySector sector = disk.Track(3, 1)[2];
        (sector.Track, sector.Side, sector.Sector).Should().Be((3, 0, 12));
        sector.Data.ToArray().Should().Equal(image.AsSpan((((3 * 2) + 1) * 5120) + (2 * 512), 512).ToArray());
        EncodedImage encoded = KayproFormat.Encode(disk);
        encoded.Losses.Should().BeEmpty();
        encoded.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  Creates a Kaypro with the SDK's ROMs.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The machine, not yet reset.</returns>
    internal static KayproMachine Create(KayproModel model = KayproModel.KayproII)
    {
        AssemblyResult monitor = KayproSdkModules.AssembleMonitor(Path.Join(Inputs, KayproSdkModules.MonitorSource), model);
        AssemblyResult characters = KayproSdkModules.AssembleCharacterGenerator(
            Path.Join(Inputs, KayproSdkModules.CharacterGeneratorSource));

        return new(new KayproRoms(monitor.Sections[0].Bytes.Span, characters.Sections[0].Bytes.Span, model));
    }

    /// <summary>
    ///  Creates a Kaypro II with disks in its drives and resets it.
    /// </summary>
    /// <param name="disks">The disks' file names (<see cref="ExternalFile"/>), drive A first.</param>
    /// <returns>The machine.</returns>
    internal static KayproMachine Boot(params string[] disks) => Boot(KayproModel.KayproII, disks);

    /// <summary>
    ///  Creates a Kaypro with disks in its drives and resets it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="disks">The disks' file names (<see cref="ExternalFile"/>), drive A first.</param>
    /// <returns>The machine.</returns>
    internal static KayproMachine Boot(KayproModel model, params string[] disks)
    {
        KayproMachine machine = Create(model);
        for (int drive = 0; drive < disks.Length; drive++)
        {
            string path = ExternalFile(disks[drive]);
            if (!File.Exists(path))
            {
                Assert.Inconclusive($"Set RETROCORE_KAYPRO to the Kaypro disks ({disks[drive]}).");
            }

            (FloppyDisk disk, string format) = Trs80DiskImage.ReadKaypro(File.ReadAllBytes(path), ".img");
            machine.Drives[drive].Insert(disk, disks[drive], format);
        }

        machine.Reset();
        return machine;
    }

    /// <summary>
    ///  Runs until the screen shows some text.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text.</param>
    /// <param name="seconds">The most seconds of machine time to run.</param>
    /// <param name="disk">The disk speed; boot fidelity tests select Normal.</param>
    internal static void RunUntil(KayproMachine machine, string text, int seconds, MediaSpeed disk = MediaSpeed.Skip)
    {
        MediaRun.Until(new KayproDebugTarget(machine), () => Screen(machine).Contains(text, StringComparison.Ordinal),
            (ulong)KayproTiming.ClockHertz * (ulong)seconds, $"Kaypro screen text \"{text}\"", disk: disk);
    }

    /// <summary>
    ///  Types text on the keyboard.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text, ASCII.</param>
    internal static void Type(KayproMachine machine, string text)
    {
        foreach (char key in text) { machine.Bus.Keyboard.Type((byte)key); }
    }

    /// <summary>
    ///  Gets the screen's text, each line ending in a line feed.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The text.</returns>
    internal static string Screen(KayproMachine machine) =>
        string.Concat(Enumerable.Range(0, KayproVideo.Rows).Select(row => Row(machine, row) + "\n"));

    /// <summary>
    ///  Gets a line of the screen's text, without trailing spaces.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="row">The line, 0-23.</param>
    /// <returns>The text.</returns>
    internal static string Row(KayproMachine machine, int row) =>
        new string([.. Enumerable.Range(0, KayproVideo.Columns)
            .Select(column => machine.Bus.Video.Character(machine.Bus.Video.Displayed(row, column)))
            .Select(character => character == '\0' ? ' ' : character)]).TrimEnd();

    // Shows text through the ROM's VIDEO_OUT from a fresh screen, calling it from RAM at $8000.
    private static void Print(KayproMachine machine, string text)
    {
        const ushort Code = 0x8000;
        byte[] program = new byte[(text.Length * 5) + 5];
        int at = 0;
        program[at++] = 0xCD;               // CALL VIDEO_RESET_ENTRY
        program[at++] = 0x06;
        program[at++] = 0x00;
        foreach (char character in text)
        {
            program[at++] = 0x0E;           // LD C,character
            program[at++] = (byte)character;
            program[at++] = 0xCD;           // CALL VIDEO_OUT_ENTRY
            program[at++] = 0x45;
            program[at++] = 0x00;
        }

        program[at++] = 0x18;               // JR *
        program[at] = 0xFE;
        for (int index = 0; index < program.Length; index++)
        {
            machine.Bus.PokeRam((ushort)(Code + index), program[index]);
        }

        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { PC = Code, SP = 0xF000 };
        for (int step = 0; step < 2_000_000 && machine.Processor.Registers.PC != Code + program.Length - 2; step++)
        {
            machine.StepInstruction();
        }
    }

    private static string Hash(AssemblyResult result) => Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span));
}
