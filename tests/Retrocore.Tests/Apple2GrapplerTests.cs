// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Grappler+'s ports, banks and interrupt, and the SDK's own firmware for it printing text and pictures.
/// </summary>
[TestClass]
public sealed class Apple2GrapplerTests
{
    private const ushort Caller = 0x0300;
    private const char ControlI = '\t';
    private const string Pangram = "THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG";

    // A picture's size on the screen.
    private const int Width = 280;
    private const int Height = 192;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");
    private static readonly Lazy<Apple2Roms> s_roms = new(() => SdkModules.BuildRoms(Apple2Model.IIeEnhanced, s_inputs));
    private static readonly Lazy<Apple2Roms> s_plusRoms = new(() => SdkModules.BuildRoms(Apple2Model.IIPlus, s_inputs));
    private static readonly Lazy<byte[]> s_firmware = new(() => SdkModules.GrapplerRom(SdkModules.AssembleGrappler(s_inputs)));

    /// <summary>
    ///  Every read port has the switches, the printer's lines and whether it has acknowledged the last character, and a
    ///  byte written at the first goes to the printer, with bit 7 clear while switch 1 is on.
    /// </summary>
    [TestMethod]
    public void ThePortsHaveThePrintersLines()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine, printer: GrapplerPrinter.Anadex);
        machine.Bus.Read(0xC090).Should().Be(0x33, "switches 3 and 4 are off, and the printer is selected and ready");
        machine.Bus.Read(0xC097).Should().Be(0x33);
        machine.Bus.Write(0xC090, 0xC1);
        machine.Bus.Read(0xC090).Should().Be(0x33, "with no printer there, the character is acknowledged at once");
        card.SevenBits = true;
        machine.Bus.Write(0xC090, 0xC1);
        card.Port.Device.Held.ToArray().Should().Equal(0xC1, 0x41);
        ((Action)(() => machine.Bus.InstallGrappler(2, new byte[0x800]))).Should().Throw<ArgumentException>();
        ((Action)(() => Install(machine))).Should().Throw<InvalidOperationException>("the slot has a card");
    }

    /// <summary>
    ///  A write with address line 0 high brings in the ROM's second bank, and a read of the card's page the first.
    /// </summary>
    [TestMethod]
    public void ThePortsAndThePageChooseTheBank()
    {
        Apple2Machine machine = Machine();
        Install(machine);
        byte[] rom = s_firmware.Value;
        rom.Length.Should().Be(Apple2GrapplerCard.RomSize);
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.None);
        machine.Bus.Read(0xC100).Should().Be(rom[0]);
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.CardRom);
        machine.Bus.Read(0xC9AA).Should().Be(rom[0x1AA]);
        machine.Bus.Write(0xC091, 0);
        machine.Bus.Read(0xC9AA).Should().Be(rom[0x9AA]);
        machine.Bus.Read(0xC142).Should().Be(rom[0x42], "the page is always the first bank's");
        machine.Bus.Read(0xC9AA).Should().Be(rom[0x1AA]);
        machine.Bus.Read(0xCFFF);
        machine.Bus.ReadArea(0xC800).Should().Be(Apple2MemoryArea.None);
    }

    /// <summary>
    ///  A character sent with address line 2 high interrupts when the printer acknowledges it, until a write with line 1
    ///  high.
    /// </summary>
    [TestMethod]
    public void TheAcknowledgeInterrupts()
    {
        Apple2Machine machine = Machine();
        Install(machine);
        machine.Bus.PortInterruptRequested.Should().BeFalse();
        machine.Bus.Write(0xC094, (byte)'A');
        machine.StepCycle();
        machine.Processor.Signals.HasFlag(ProcessorSignals.InterruptRequest).Should().BeTrue();
        (machine.Bus.Read(0xC090) & 0x81).Should().Be(0x81);
        machine.Bus.Write(0xC092, 0);
        machine.StepCycle();
        machine.Processor.Signals.HasFlag(ProcessorSignals.InterruptRequest).Should().BeFalse();
        machine.Bus.Write(0xC090, (byte)'B');
        machine.StepCycle();
        machine.Bus.PortInterruptRequested.Should().BeFalse();

        machine.Bus.RemoveGrappler(1);
        machine.Bus.ReadArea(0xC100).Should().Be(Apple2MemoryArea.None);
        ((Action)(() => machine.Bus.RemoveGrappler(1))).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  PR#1 prints what BASIC does, each line ended by a carriage return and a line feed, with bit 7 clear.
    /// </summary>
    /// <param name="plus">Whether the machine is a II Plus, whose processor and Monitor differ.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void PrintsFromBasic(bool plus)
    {
        Apple2Machine machine = Machine(plus);
        Apple2GrapplerCard card = Install(machine);
        Prompt(machine);
        Type(machine, "10 PR#1:PRINT \"HELLO\":PRINT 6*7:PRINT 1,2,3:PR#0:PRINT \"SCREEN\"\rRUN\r");
        Drain(machine, card);
        Text(card).Should().Be($"HELLO\r\n42\r\n1{Spaces(15)}2{Spaces(15)}3\r\n");
    }

    /// <summary>
    ///  Fast printing changes host pacing, but not the raw output or the guest cycles used to print a page.
    /// </summary>
    [TestMethod]
    public void FastPrintKeepsTheRawPageAndItsGuestTiming()
    {
        var normal = PrintPage(fast: false);
        var fast = PrintPage(fast: true);
        fast.Raw.Should().Equal(normal.Raw);
        fast.Cycles.Should().Be(normal.Cycles);

        static (byte[] Raw, ulong Cycles) PrintPage(bool fast)
        {
            using Apple2DebugTarget target = Apple2DebugTarget.Launch(new() { ["roms"] = "sdk", ["printer"] = "mx80" });
            Apple2Machine machine = target.Machine;
            MediaSpeedPolicy pacing = new(target) { FastPrint = fast };
            IPrintJob job = target.Devices.Installed.OfType<OutputDevice>().Select(device => device.Job).OfType<IPrintJob>().Single();
            Prompt(machine);
            pacing.PrintingAccelerated.Should().BeFalse();
            Type(machine, "10 PR#1:PRINT \"THE QUICK BROWN FOX\":PRINT \"JUMPS OVER THE LAZY DOG\":PRINT CHR$(12);:PR#0\rRUN\r");
            bool unthrottled = false;
            ulong limit = target.CycleCount + (ulong)target.ClockHertz * 15;
            while (!job.Unsaved.Contains((byte)'\f') && target.CycleCount < limit)
            {
                Run(machine, 1_000);
                unthrottled |= pacing.PrintingAccelerated;
            }

            byte[] raw = job.Save("prn");
            raw.Should().Contain((byte)'\f');
            Encoding.ASCII.GetString(raw).Should().Contain("JUMPS OVER THE LAZY DOG");
            unthrottled.Should().Be(fast);
            return (raw, target.CycleCount);
        }
    }

    /// <summary>
    ///  What BASIC prints comes out on a printer's page, upright and with its lines a sixth of an inch apart, at the
    ///  printer's own speed too, and in the text file.
    /// </summary>
    /// <param name="id">What the launch calls the printer.</param>
    /// <param name="speed">How fast it prints.</param>
    [TestMethod]
    [DataRow("mx80", "real")]
    [DataRow("mx80", "full")]
    [DataRow("fx80", "real")]
    [DataRow("fx850", "full")]
    [DataRow("gemini10x", "real")]
    public void PrintsTextOnAPrinter(string id, string speed)
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine, id, speed);
        Prompt(machine);
        Type(machine, "10 PR#1:PRINT \"HELLO\":PRINT 6*7:PR#0\rRUN\r");
        Drain(machine, card);
        Text(card).Should().Be("HELLO\r\n42\r\n");
        Encoding.UTF8.GetString(TakePages(card, "TXT")).Trim().Should().Be("HELLO\n42");
        int inch = StepsPerInch(id);
        EpsonPage page = new(PdfPages.Read(TakePages(card, "PDF"))[0], inch);

        // The H's sides are straight, which italics' aren't.
        string[] letter = page.Character(steps: 0, column: 0);
        letter[..7].Should().OnlyContain(row => row[0] == '#');
        letter[3].Should().StartWith("#.#.#.#.#");
        page.Character(steps: inch / 6, column: 0)[..7].Should().Contain(row => row.Contains('#'));
        page.Character(steps: inch / 6, column: 2).Should().OnlyContain(row => !row.Contains('#'));
    }

    /// <summary>
    ///  What BASIC prints comes out on a Microline's page too, whose graphics are characters with the eighth bit set.
    /// </summary>
    /// <param name="id">What the launch calls the printer.</param>
    [TestMethod]
    [DataRow("ml80")]
    [DataRow("ml82a")]
    [DataRow("ml83a")]
    public void PrintsTextOnAnOkidata(string id)
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine, id, speed: "real");
        card.Printer.Should().Be(GrapplerPrinter.Okidata);
        Prompt(machine);
        Type(machine, "10 PR#1:PRINT \"HELLO\":PRINT 6*7:PR#0\rRUN\r");
        Drain(machine, card);
        Encoding.UTF8.GetString(TakePages(card, "TXT")).Trim().Should().Be("HELLO\n42");
    }

    /// <summary>
    ///  The hi-res screen comes out dot for dot on a printer's page, its bands of seven rows without a gap.
    /// </summary>
    /// <param name="id">What the launch calls the printer.</param>
    [TestMethod]
    [DataRow("mx80")]
    [DataRow("fx80")]
    [DataRow("jx80")]
    [DataRow("fx850")]
    [DataRow("gemini10x")]
    public void PrintsTheHiResScreenOnAPrinter(string id)
    {
        // The firmware goes to the picture by 16 spaces, each 6 of its columns wide, or on a Star by blank
        // columns: half of what 280 leaves of the line's 480.
        int blank = id == "gemini10x" ? (480 - 280) / 2 : 16 * 6;
        int inch = StepsPerInch(id);
        (byte[] printed, Func<int, int, bool> dot) = PrintPicture("G", GrapplerPrinter.Epson, id);
        EpsonPage page = new(PdfPages.Read(printed)[0], inch);
        for (int y = 0; y < Height; y++)
        {
            string expected = string.Concat(Enumerable.Range(0, Width).Select(x => dot(x, y) ? '#' : '.'));
            page.Row(steps: y / 7 * 7 * inch / 72, pin: (y % 7) + 1, dots: 480).Should().Be((new string('.', blank) + expected).TrimEnd('.'), $"of row {y}");
        }
    }

    /// <summary>
    ///  The guide's text commands. In the BASIC here, <c>D$</c> is Control-I.
    /// </summary>
    /// <param name="statements">What the program does between <c>PR#1</c> and <c>PR#0</c>.</param>
    /// <param name="expected">What prints.</param>
    [TestMethod]
    [DataRow($"PRINT D$;\"20N\";:PRINT \"{Pangram}\"", "THE QUICK BROWN FOX \r\nJUMPS OVER THE LAZY \r\nDOG\r\n", DisplayName = "N")]
    [DataRow($"PRINT D$;\"30N\";:PRINT D$;\"20R\";:PRINT \"{Pangram}\"", "THE QUICK BROWN FOX \r\nJUMPS OVER THE LAZY \r\nDOG\r\n", DisplayName = "R")]
    [DataRow("PRINT D$;\"3L\";:PRINT 1:PRINT 2", "   1\r\n   2\r\n   ", DisplayName = "L")]
    [DataRow("PRINT D$;\"2P\";:PRINT 1:PRINT 2:PRINT 3", "1\r\n2\r\n\n\n\n\n\n\n3\r\n", DisplayName = "P")]
    [DataRow("PRINT D$;\"K\";:PRINT 1:PRINT D$;\"A\";:PRINT 2", "1\r2\r\n", DisplayName = "K and A")]
    [DataRow("PRINT CHR$(7);1:PRINT D$;\"B\";:PRINT CHR$(7);2:PRINT D$;\"C\";:PRINT CHR$(7);3", "1\r\n\u00072\r\n3\r\n", DisplayName = "B and C")]
    [DataRow("PRINT D$;CHR$(25);:PRINT D$;\"20N\":PRINT CHR$(25);\"K\";:PRINT 2", "\t20N\r\n2\r", DisplayName = "Another control character")]
    [DataRow("PRINT D$;\"T\";:PRINT D$;\"20N\":PRINT 2", "\u0089\u00B2\u00B0\u00CE\u008D\u00B2\u008D", DisplayName = "T")]
    [DataRow("PRINT D$;\"V\";", "RETROCORE SDK GRAPPLER+ FIRMWARE\r\n", DisplayName = "V")]
    [DataRow("PRINT 1;:HTAB 9:PRINT 2;:POKE 36,12:PRINT 3;TAB(20);4", "1       2   3      4\r\n", DisplayName = "Tabs")]
    [DataRow("PRINT \"AB\";D$;\"K\";:PRINT \"C\"", "ABC\r", DisplayName = "A command in a line")]
    public void ObeysTheTextCommands(string statements, string expected) => Print(statements).Should().Be(expected);

    /// <summary>
    ///  Command I shows on the screen what prints, and N stops it. Command H passes bit 7 on, which X stops.
    /// </summary>
    [TestMethod]
    public void ObeysTheScreenAndBit7Commands()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine);
        Prompt(machine);
        Type(
            machine,
            "10 D$=CHR$(9):HOME:PR#1:PRINT D$;\"0N\";:PRINT \"UNSEEN\":PRINT D$;\"I\";:PRINT \"SEEN\"\r"
                + "20 PRINT D$;\"H\";:PRINT \"A\";CHR$(66);D$;\"X\";:PRINT \"A\";:PR#0\rRUN\r");

        Drain(machine, card);
        byte[] printed = card.Port.Device.Held.ToArray();
        Encoding.Latin1.GetString(printed).Should().Be("UNSEEN\r\nSEEN\r\n\u00C1\u00C2A");
        string screen = Screen(machine);
        screen.Should().Contain("SEEN").And.NotContain("UNSEEN");
    }

    /// <summary>
    ///  Commands U and 1U give each character to a routine of the user's, in main memory and in the language card, which
    ///  returns through the card's own entries.
    /// </summary>
    /// <param name="card">Whether the routine is in the language card.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CallsTheUsersRoutine(bool card)
    {
        const ushort Buffer = 0x0380;
        Apple2Machine machine = Machine();
        Apple2GrapplerCard grappler = Install(machine);
        Prompt(machine);

        // stx $07 / ldx $06 / sta Buffer,x / inc $06 / ldx $07 / jmp $CF03, or $CF00
        byte[] code = [0x86, 0x07, 0xA6, 0x06, 0x9D, 0x80, 0x03, 0xE6, 0x06, 0xA6, 0x07, 0x4C, card ? (byte)0x00 : (byte)0x03, 0xCF];
        for (int i = 0; i < code.Length; i++)
        {
            Apple2MemoryArea area = card ? Apple2MemoryArea.MainLanguageCard : Apple2MemoryArea.MainRam;
            machine.Bus.PokeArea(area, (ushort)((card ? 0xD000 : 0x0300) + i), code[i]).Should().BeTrue();
        }

        Type(machine, $"10 POKE 6,0:PR#1:PRINT CHR$(9);\"{(card ? "1U" : "U")}\";:PRINT \"HELLO\";:PR#0:PRINT 6*7\rRUN\r");
        Drain(machine, grappler);
        Text(grappler).Should().BeEmpty();
        machine.Bus.Peek(6).Should().Be(5);
        string.Concat(Enumerable.Range(0, 5).Select(i => (char)(machine.Bus.Peek((ushort)(Buffer + i)) & 0x7F))).Should().Be("HELLO");
        Screen(machine).Should().Contain("42", "BASIC goes on, with its ROM back in place");
    }

    /// <summary>
    ///  Command S prints the text screen, and 2S both pages side by side.
    /// </summary>
    [TestMethod]
    public void PrintsTheTextScreen()
    {
        string printed = Print("VTAB 3:HTAB 5:PR#0:PRINT \"LEFT\";:PR#1:PRINT D$;\"S\"");
        string[] lines = printed.Split("\r\n");
        lines.Should().HaveCountGreaterThanOrEqualTo(24);
        lines[2].TrimEnd().Should().Be($"{Spaces(20)}    LEFT", "the screen is 40 columns in the middle of the paper's 80");

        // Page 2's first line has bytes of the program's own in it, all A's.
        printed = Print("VTAB 1:HTAB 1:PR#0:PRINT \"LEFT\";:FOR I=2048 TO 2087:POKE I,193:NEXT:PR#1:PRINT D$;\"2S\"", start: 0x4000);
        printed.Split("\r\n")[0].Should().Be($"LEFT{Spaces(36)}{new string('A', 40)}");
    }

    /// <summary>
    ///  Command S prints inverse capitals and small letters as plain ones while a IIe shows its other character set. The
    ///  enhanced IIe's pictures print as spaces, where the original's set has the capitals again.
    /// </summary>
    /// <param name="model">The machine.</param>
    /// <param name="expected">What prints.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIe, "AABb")]
    [DataRow(Apple2Model.IIeEnhanced, "A Bb")]
    public void PrintsTheOtherCharacterSet(Apple2Model model, string expected)
    {
        Apple2Machine machine = new(model, SdkModules.BuildRoms(model, s_inputs));
        Apple2GrapplerCard card = Install(machine);
        Prompt(machine);
        machine.Bus.Write(0xC00F, 0);

        // Line 10 of the screen.
        byte[] codes = [0x01, 0x41, 0x02, 0x62];
        for (int i = 0; i < codes.Length; i++) { machine.Bus.SetRam(auxiliary: false, (ushort)(0x0528 + i), codes[i]); }
        Type(machine, "PR#1:PRINT CHR$(9);\"S\";CHR$(13);:PR#0\r");
        Drain(machine, card);
        Text(card).Split("\r\n")[10].Trim().Should().Be(expected);
    }

    /// <summary>
    ///  Command 8S prints the 80-column screen for Pascal, whose memory is where the Monitor's is for BASIC.
    /// </summary>
    [TestMethod]
    public void PrintsThe80ColumnScreenForPascal()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine);
        machine.Bus.SetRam(auxiliary: true, 0x0400, 0xC1);
        machine.Bus.SetRam(auxiliary: false, 0x0400, 0xC2);
        machine.Bus.PokeArea(Apple2MemoryArea.MainLanguageCard, 0xFBB3, 0).Should().BeTrue();
        machine.Bus.Read(0xC080);
        Pascal(machine, entry: 0x0D);
        foreach (char character in "\u00198S\r") { Pascal(machine, entry: 0x0F, a: (byte)character); }
        Text(card).Split('\r')[0].Should().HaveLength(80).And.StartWith("AB");
    }

    /// <summary>
    ///  Command G's columns of dots, in each printer's own graphics commands, are the screen's.
    /// </summary>
    /// <param name="printer">The printer.</param>
    [TestMethod]
    [DataRow(GrapplerPrinter.Epson)]
    [DataRow(GrapplerPrinter.CItoh)]
    [DataRow(GrapplerPrinter.Star)]
    [DataRow(GrapplerPrinter.Anadex)]
    [DataRow(GrapplerPrinter.Okidata)]
    [DataRow(GrapplerPrinter.AppleDotMatrix)]
    [DataRow(GrapplerPrinter.Okidata84)]
    public void PrintsTheHiResScreen(GrapplerPrinter printer)
    {
        (byte[] printed, Func<int, int, bool> dot) = PrintPicture("G", printer);
        List<bool[]> rows = Rows(printed, printer, Height);
        for (int y = 0; y < Height; y++)
        {
            bool[] row = rows[y];
            row.Length.Should().BeGreaterThanOrEqualTo(Width);
            row[..^Width].Should().NotContain(unexpected: true, "the picture is moved right by columns without dots");
            row[^Width..].Should().Equal(Enumerable.Range(0, Width).Select(x => dot(x, y)), $"of row {y}");
        }

        rows.Skip(Height).SelectMany(row => row).Should().NotContain(unexpected: true);
    }

    /// <summary>
    ///  The picture's options on an Epson: page 2, inverted, rotated, double size and both pages side by side.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="width">The picture's columns.</param>
    /// <param name="height">Its rows.</param>
    [TestMethod]
    [DataRow("G2", 280, 192)]
    [DataRow("GI", 280, 192)]
    [DataRow("GR", 192, 280)]
    [DataRow("GD", 560, 384)]
    [DataRow("GS", 560, 192)]
    [DataRow("GDR", 384, 560)]
    [DataRow("G2IR", 192, 280)]
    public void ObeysThePicturesOptions(string command, int width, int height)
    {
        (byte[] printed, Func<int, int, bool> dot) = PrintPicture(command, GrapplerPrinter.Epson);
        List<bool[]> rows = Rows(printed, GrapplerPrinter.Epson, height);
        bool inverted = command.Contains('I', StringComparison.Ordinal);
        int size = command.Contains('D', StringComparison.Ordinal) ? 2 : 1;
        for (int y = 0; y < height; y++)
        {
            int row = y;

            // Turned a quarter clockwise, the picture's top is the screen's left, read from the bottom up.
            rows[y].Should().Equal(
                Enumerable.Range(0, width).Select(x => inverted != (command.Contains('R', StringComparison.Ordinal)
                    ? dot(row / size, Height - 1 - (x / size))
                    : dot(x / size, row / size))),
                $"of row {y}");
        }
    }

    /// <summary>
    ///  Option <c>e</c> prints both memories' dots at twice the density, in the middle of the paper or at the margin,
    ///  and leaves 80STORE as it was. The options that do not go with it are ignored.
    /// </summary>
    /// <param name="command">The command, after a margin of 10.</param>
    /// <param name="printer">The printer.</param>
    /// <param name="blank">The columns without dots before the picture.</param>
    /// <param name="spaces">The spaces before it, for the printers that take them.</param>
    [TestMethod]
    [DataRow("Ge", GrapplerPrinter.Epson, 0, 16)]
    [DataRow("GeL", GrapplerPrinter.Epson, 0, 10)]
    [DataRow("GeMDRE", GrapplerPrinter.Epson, 0, 16)]
    [DataRow("Ge", GrapplerPrinter.Star, 200, 0)]
    [DataRow("GeL", GrapplerPrinter.Star, 120, 0)]
    public void PrintsDoubleHiRes(string command, GrapplerPrinter printer, int blank, int spaces)
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine, printer);
        Prompt(machine);
        Fill(machine);
        for (int address = 0x2000; address < 0x4000; address++)
        {
            machine.Bus.SetRam(auxiliary: true, (ushort)address, (byte)((address * 11) ^ (address >> 6)));
        }

        // 80STORE, with the 40-column screen.
        machine.Bus.Write(0xC001, 0);
        Type(machine, $"PR#1:PRINT CHR$(9);\"10L\";CHR$(9);\"{command}\";CHR$(13);:PR#0\r");
        Drain(machine, card);
        (machine.Bus.Read(0xC018) & 0x80).Should().Be(0x80);
        byte[] printed = card.Port.Device.Held.ToArray();
        printed.AsSpan(printed.AsSpan().IndexOf("\eL"u8) - spaces - 1, spaces + 1).ToArray()
            .Should().Equal([(byte)7, .. Enumerable.Repeat((byte)' ', spaces)], "the line spacing comes before them");

        List<bool[]> rows = Rows(printed, printer, Height);
        for (int y = 0; y < Height; y++)
        {
            int line = 0x2000 | ((y & 7) << 10) | (((y >> 3) & 7) << 7) | ((y >> 6) * 40);
            rows[y].Should().Equal(
                [.. new bool[blank], .. Enumerable.Range(0, 2 * Width).Select(x => Dot(line, x))],
                $"of row {y}");
        }

        // The auxiliary memory's byte comes first of each two.
        bool Dot(int line, int x)
        {
            Apple2MemoryArea area = (x / 7 % 2) == 0 ? Apple2MemoryArea.AuxiliaryRam : Apple2MemoryArea.MainRam;
            machine.Bus.PeekArea(area, (ushort)(line + (x / 14)), out byte value).Should().BeTrue();
            return ((value >> (x % 7)) & 1) != 0;
        }
    }

    /// <summary>
    ///  Option <c>e</c> prints the usual screen on a II Plus, whose keyboard answers where a IIe's switches are, and
    ///  takes no key.
    /// </summary>
    [TestMethod]
    public void DoubleHiResTakesNoKey()
    {
        Apple2Machine machine = Machine(plus: true);
        Apple2GrapplerCard card = Install(machine);
        Prompt(machine);
        Fill(machine);
        Type(machine, "PR#1:PRINT CHR$(9);\"G\";CHR$(101);CHR$(13);:PR#0\rPRINT 6*7\r");
        Drain(machine, card);
        Rows(card.Port.Device.Held.ToArray(), GrapplerPrinter.Epson, Height)[0].Should().HaveCount(Width);
        Screen(machine).Should().Contain("PRINT 6*7").And.Contain("42").And.NotContain("ERROR");
    }

    /// <summary>
    ///  Option <c>E</c> prints each dot twice at twice the density, <c>*</c> chooses the density by its number, and
    ///  <c>*</c> without one does nothing.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="start">What starts each band.</param>
    /// <param name="times">How often each dot prints.</param>
    [TestMethod]
    [DataRow("GE", "\eL\u0030\u0002", 2)]
    [DataRow("G*5", "\e*\u0005\u0018\u0001", 1)]
    [DataRow("G*2*5", "\e*\u0005\u0018\u0001", 1)]
    [DataRow("G*1E", "\e*\u0001\u0018\u0001", 1)]
    [DataRow("G*", "\eK\u0018\u0001", 1)]
    [DataRow("G*E", "\eL\u0030\u0002", 2)]
    public void ChoosesTheDensity(string command, string start, int times)
    {
        (byte[] printed, Func<int, int, bool> dot) = PrintPicture(command, GrapplerPrinter.Epson);
        Encoding.Latin1.GetString(printed).Split(start).Should().HaveCount(29, "192 rows are 28 bands");
        List<bool[]> rows = Rows(printed, GrapplerPrinter.Epson, Height);
        for (int y = 0; y < Height; y++)
        {
            rows[y].Should().Equal(Enumerable.Range(0, times * Width).Select(x => dot(x / times, y)), $"of row {y}");
        }
    }

    /// <summary>
    ///  Option <c>L</c> starts the picture at the left margin, counted in characters.
    /// </summary>
    /// <param name="margin">The margin.</param>
    /// <param name="printer">The printer.</param>
    /// <param name="blank">The columns without dots before the picture.</param>
    [TestMethod]
    [DataRow(0, GrapplerPrinter.Star, 0)]
    [DataRow(10, GrapplerPrinter.Star, 60)]
    [DataRow(50, GrapplerPrinter.Star, 300)]
    [DataRow(0, GrapplerPrinter.Anadex, 0)]
    [DataRow(10, GrapplerPrinter.Anadex, 70)]
    [DataRow(0, GrapplerPrinter.Okidata, 0)]
    [DataRow(10, GrapplerPrinter.Okidata, 70)]
    public void StartsAtTheMargin(int margin, GrapplerPrinter printer, int blank)
    {
        (byte[] printed, Func<int, int, bool> dot) = PrintPicture($"{margin}L{ControlI}GL", printer);
        List<bool[]> rows = Rows(printed, printer, Height);
        for (int y = 0; y < Height; y++)
        {
            rows[y].Should().Equal([.. new bool[blank], .. Enumerable.Range(0, Width).Select(x => dot(x, y))], $"of row {y}");
        }
    }

    /// <summary>
    ///  Option <c>M</c> prints the lines above the text window 20 characters in, and the window below. Two pages side by
    ///  side are wider than the paper, and start at its edge.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="spaces">The spaces before the picture.</param>
    /// <param name="width">Its columns.</param>
    [TestMethod]
    [DataRow("GM", 20, 280)]
    [DataRow("GMRDL", 20, 280)]
    [DataRow("GMS", 0, 560)]
    public void PrintsTheTextWindow(string command, int spaces, int width)
    {
        const int Lines = 160;
        (byte[] printed, Func<int, int, bool> dot) = PrintPicture(command, GrapplerPrinter.Epson);
        List<bool[]> rows = Rows(printed, GrapplerPrinter.Epson, Lines);
        for (int y = 0; y < Lines; y++)
        {
            rows[y].Should().Equal(Enumerable.Range(0, width).Select(x => dot(x, y)), $"of row {y}");
        }

        string text = Encoding.Latin1.GetString(printed);
        text.StartsWith($"\eA\a{Spaces(spaces)}\eK", StringComparison.Ordinal).Should().BeTrue();
        text[text.LastIndexOf('\e')..].Should().Contain($"{Spaces(20)}WINDOW{Spaces(34)}\r\n");
    }

    /// <summary>
    ///  Pascal 1.1's entries, found by their offsets in the card's page, set the card up, write and say whether the
    ///  printer is ready. A carriage return goes alone, as Pascal sends its own line feeds.
    /// </summary>
    [TestMethod]
    public void AnswersPascalsEntries()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine);
        machine.Bus.Peek(0xC105).Should().Be(0x38);
        machine.Bus.Peek(0xC107).Should().Be(0x18);
        machine.Bus.Peek(0xC10B).Should().Be(0x01);
        machine.Bus.Peek(0xC10C).Should().Be(0x14, "a printer card");

        Pascal(machine, entry: 0x0D).X.Should().Be(0);
        foreach (char character in "OK\r") { Pascal(machine, entry: 0x0F, a: (byte)character).X.Should().Be(0); }
        Text(card).Should().Be("OK\r");
        Pascal(machine, entry: 0x10, a: 0).Status.HasFlag(StatusRegister.Carry).Should().BeTrue("it can print");
        Pascal(machine, entry: 0x10, a: 1).Status.HasFlag(StatusRegister.Carry).Should().BeFalse("it has nothing to read");
        Pascal(machine, entry: 0x0E).X.Should().Be(3, "it can't be read");

        // The commands start with Control-Y.
        foreach (char character in "\u0019A\u0019\r") { Pascal(machine, entry: 0x0F, a: (byte)character); }
        Pascal(machine, entry: 0x0F, a: (byte)'\r');
        Text(card).Should().StartWith("OK\r").And.EndWith("\r\n");
    }

    /// <summary>
    ///  Pascal 1.0 and CP/M call fixed addresses in the shared space, with the character in the slot's screen hole.
    /// </summary>
    [TestMethod]
    public void AnswersPascal10AndCpm()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine);
        byte[] code =
        [
            0xAD, 0xFF, 0xCF,       // lda $CFFF
            0xAD, 0x00, 0xC1,       // lda $C100
            0xA2, 0xC1, 0xA0, 0x10, // ldx #$C1 / ldy #$10
            0x20, 0x00, 0xC8,       // jsr $C800
            0xA9, (byte)'Z',        // lda #'Z'
            0x8D, 0x79, 0x06,       // sta $05B8 + $C1
            0xA2, 0xC1, 0xA0, 0x10, // ldx #$C1 / ldy #$10
            0x20, 0xAA, 0xC9,       // jsr $C9AA
        ];

        Call(machine, code);
        Text(card).Should().Be("Z");
    }

    /// <summary>
    ///  Two cards print side by side, each with its own commands and its own turn at the shared pages.
    /// </summary>
    [TestMethod]
    public void TwoCardsWorkTogether()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard first = Install(machine);
        Apple2GrapplerCard second = machine.Bus.InstallGrappler(2, s_firmware.Value, GrapplerPrinter.CItoh);
        machine.Devices.Select(device => device.Id).Should().Contain(["slot1printer", "slot2printer"]);
        Prompt(machine);
        Type(machine, "10 PR#1:PRINT CHR$(9);\"K\";:PRINT \"ONE\":PR#2:PRINT \"TWO\":PR#0\rRUN\r");
        Drain(machine, first);
        Drain(machine, second);
        Text(first).Should().Be("ONE\r");
        Text(second).Should().Be("TWO\r\n");
    }

    /// <summary>
    ///  With Orange Micro's ROMs in <c>%USERPROFILE%\Retrocore\apple2-card-roms</c> (or
    ///  <c>RETROCORE_APPLE2_CARD_ROMS</c>), what the SDK's firmware prints is what theirs does.
    /// </summary>
    /// <param name="rom">The dump.</param>
    [TestMethod]
    [DataRow("grappler-plus-1.1-1982.bin")]
    [DataRow("grappler-plus-3.2.bin")]
    public void PrintsWhatTheOriginalDoes(string rom)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_APPLE2_CARD_ROMS")
            ?? Path.Join(ExternalTestData.Root, "apple2-card-roms");

        string path = Path.Join(directory, rom);
        if (!File.Exists(path)) { Assert.Inconclusive($"The Grappler+'s ROM dump ({path}) is missing."); }
        byte[] original = File.ReadAllBytes(path);
        (GrapplerPrinter, string)[] both =
        [
            (GrapplerPrinter.Epson, $"{ControlI}20N\rPRINT \"{Pangram}\"\r"),
            (GrapplerPrinter.Epson, $"{ControlI}30N\r{ControlI}20R\r{ControlI}5L\rPRINT \"{Pangram}\"\r"),
            (GrapplerPrinter.Epson, $"{ControlI}3P\rPRINT 1\rPRINT 2\rPRINT 3\r"),
            (GrapplerPrinter.Epson, $"{ControlI}K\rPRINT 1\r{ControlI}A\rPRINT 2\r{ControlI}C\rPRINT CHR$(7)\"X\"\r"),
            (GrapplerPrinter.CItoh, $"{ControlI}G\r"),
            (GrapplerPrinter.CItoh, $"{ControlI}GDR\r")
        ];

        // What version 1.1 does not have, or does another way.
        (GrapplerPrinter, string)[] later =
        [
            (GrapplerPrinter.CItoh, $"{ControlI}GS\r"),
            (GrapplerPrinter.AppleDotMatrix, $"{ControlI}GD\r"),
            (GrapplerPrinter.Anadex, $"{ControlI}GR\r"),
            (GrapplerPrinter.Transparent, $"{ControlI}20N\rPRINT \"{Pangram}\"\r")
        ];

        bool first = rom.Contains("1.1", StringComparison.Ordinal);
        foreach ((GrapplerPrinter printer, string commands) in first ? both : [.. both, .. later])
        {
            Printed(s_firmware.Value).SequenceEqual(Printed(original)).Should().BeTrue($"{printer} prints {commands}");

            byte[] Printed(byte[] firmware)
            {
                Apple2Machine machine = Machine(plus: true);
                Apple2GrapplerCard card = machine.Bus.InstallGrappler(1, firmware, printer);
                Prompt(machine);
                Fill(machine);
                Type(machine, $"PR#1\r{commands}");
                Drain(machine, card);
                card.Port.Device.Held.Length.Should().BeGreaterThan(20);
                return card.Port.Device.Held.ToArray();
            }
        }
    }

    private static Apple2Machine Machine(bool plus = false) => plus
        ? new(Apple2Model.IIPlus, s_plusRoms.Value)
        : new(Apple2Model.IIeEnhanced, s_roms.Value);

    private static Apple2GrapplerCard Install(Apple2Machine machine, GrapplerPrinter printer = GrapplerPrinter.Epson) =>
        machine.Bus.InstallGrappler(1, s_firmware.Value, printer);

    // With one of the launch's printers on the card.
    private static Apple2GrapplerCard Install(Apple2Machine machine, string id, string speed)
    {
        JsonObject args = new() { ["printer"] = id, ["printerSpeed"] = speed };
        return machine.Bus.InstallGrappler(
            1,
            s_firmware.Value,
            GrapplerCards.Printer(args),
            connect: GrapplerCards.Connector(args));
    }

    // Prints from a program, which can start somewhere else to leave the second text page free.
    private static string Print(string statements, int start = 0)
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine);
        Prompt(machine);
        if (start != 0) { Type(machine, $"POKE 104,{start >> 8}:POKE {start},0:NEW\r"); }
        Type(machine, $"10 D$=CHR$(9):HOME:PR#1:{statements}:PR#0\rRUN\r");
        Drain(machine, card);
        return Text(card);
    }

    // Prints a hi-res picture. The function has each dot of the screen: with both pages side by side, page 2's from 280.
    // It can go to one of the launch's printers, whose PDF file is then what printed.
    private static (byte[] Printed, Func<int, int, bool> Dot) PrintPicture(
        string command,
        GrapplerPrinter printer,
        string? id = null)
    {
        Apple2Machine machine = Machine(plus: true);
        Apple2GrapplerCard card = id is null ? Install(machine, printer) : Install(machine, id, speed: "full");
        Prompt(machine);
        Fill(machine);

        // On the first line of the text window.
        for (int i = 0; i < 6; i++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(0x0650 + i), (byte)("WINDOW"[i] | 0x80));
        }

        Type(machine, $"PR#1:PRINT CHR$(9);\"{command}\";CHR$(13);:PR#0\r");
        Drain(machine, card);
        int first = command.Contains('2', StringComparison.Ordinal) ? 0x4000 : 0x2000;
        return (id is null ? card.Port.Device.Held.ToArray() : TakePages(card, "PDF"), Dot);

        bool Dot(int x, int y)
        {
            int page = first + (x / Width * 0x2000);
            int line = ((y & 7) << 10) | (((y >> 3) & 7) << 7) | ((y >> 6) * 40);
            return ((machine.Bus.Peek((ushort)(page + line + (x % Width / 7))) >> (x % Width % 7)) & 1) != 0;
        }
    }

    // Reads the rows of dots back from what was sent to a printer. Each band is 7 dots high, or the Anadex's 6.
    private static List<bool[]> Rows(byte[] sent, GrapplerPrinter printer, int height)
    {
        List<List<int>> bands = [];
        int at = Array.IndexOf(sent, printer is GrapplerPrinter.Anadex or GrapplerPrinter.Okidata ? (byte)0x1C : (byte)0x1B);
        at.Should().BeGreaterThanOrEqualTo(0);
        switch (printer)
        {
            // $1C, then the dots as printing characters and a digit for each line feed, to $1D.
            case GrapplerPrinter.Anadex:
                bands.Add([]);
                for (at++; sent[at] != 0x1D; at++)
                {
                    if (sent[at] >= 0x40) { bands[^1].Add(sent[at] & 0x3F); } else { bands.Add([]); }
                }

                bands.RemoveAt(bands.Count - 1);
                break;

            // $1C $03, then the dots, with $03 $0E a line feed and return, and $03 $02 the end.
            case GrapplerPrinter.Okidata:
                sent[at + 1].Should().Be(0x03);
                bands.Add([]);
                for (at += 2; ; at++)
                {
                    if (sent[at] != 0x03)
                    {
                        bands[^1].Add(sent[at]);
                        continue;
                    }

                    at++;
                    if (sent[at] == 0x02) { break; }
                    if (sent[at] == 0x0E) { bands.Add([]); } else { bands[^1].Add(sent[at]); }
                }

                break;

            // An escape, a count and as many columns.
            default:
                for (; at < sent.Length; at++)
                {
                    if (sent[at] != 0x1B) { continue; }
                    int count = 0;
                    switch ((printer, (char)sent[at + 1]))
                    {
                        case (GrapplerPrinter.Epson or GrapplerPrinter.Star, 'K' or 'L'):
                            count = sent[at + 2] | (sent[at + 3] << 8);
                            at += 4;
                            break;
                        case (GrapplerPrinter.Epson, '*'):
                            count = sent[at + 3] | (sent[at + 4] << 8);
                            at += 5;
                            break;
                        case (GrapplerPrinter.CItoh, 'S') or (GrapplerPrinter.AppleDotMatrix, 'G'):
                            count = int.Parse(Encoding.ASCII.GetString(sent, at + 2, 4), System.Globalization.CultureInfo.InvariantCulture);
                            at += 6;
                            break;
                        case (GrapplerPrinter.Okidata84, '%') when sent[at + 2] == '2':
                            count = (sent[at + 3] << 7) | sent[at + 4];
                            at += 5;
                            break;
                    }

                    if (count == 0) { continue; }
                    bands.Add([.. sent.AsSpan(at, count).ToArray().Select(value => (int)value)]);
                    at += count - 1;
                }

                break;
        }

        int dots = printer == GrapplerPrinter.Anadex ? 6 : 7;
        bool topIsLow = printer is GrapplerPrinter.CItoh or GrapplerPrinter.Okidata or GrapplerPrinter.AppleDotMatrix;
        bands.Should().HaveCount((height + dots - 1) / dots);
        return
        [
            .. bands.SelectMany(band => Enumerable.Range(0, dots).Select(row =>
                band.Select(column => ((column >> (topIsLow ? row : dots - 1 - row)) & 1) != 0).ToArray()))
        ];
    }

    // Puts a pattern with no two bands alike in both hi-res pages.
    private static void Fill(Apple2Machine machine)
    {
        for (int address = 0x2000; address < 0x6000; address++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)address, (byte)((address * 37) ^ (address >> 5)));
        }
    }

    // Resets into BASIC's prompt.
    private static void Prompt(Apple2Machine machine)
    {
        machine.Reset();
        machine.Processor.StepCycle();
        machine.Bus.SetRam(auxiliary: false, 0x03F2, 0);
        Run(machine, 3_000_000);
    }

    private static void Type(Apple2Machine machine, string text)
    {
        foreach (char key in text) { machine.Bus.QueueKey((byte)key); }
    }

    private static void Run(Apple2Machine machine, int cycles)
    {
        for (int i = 0; i < cycles; i++) { machine.StepCycle(); }
    }

    // Runs until the typed keys are taken and nothing has printed for a third of a second.
    private static void Drain(Apple2Machine machine, Apple2GrapplerCard card)
    {
        int quiet = 0;
        int length = -1;
        for (int i = 0; i < 6000 && quiet < 15; i++)
        {
            Run(machine, 20_000);
            bool same = machine.Bus.KeysWaiting == 0 && card.Port.Device.Held.Length == length;
            quiet = same ? quiet + 1 : 0;
            length = card.Port.Device.Held.Length;
        }

        quiet.Should().Be(15, "the program ends");
    }

    /// <summary>
    ///  A Centronics 779 on the card prints what BASIC does too, with one line feed for each line.
    /// </summary>
    [TestMethod]
    public void PrintsTextOnACentronics()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine, "centronics779", speed: "full");
        Prompt(machine);
        Type(machine, "10 PR#1:PRINT \"HELLO\":PRINT 6*7:PR#0\rRUN\r");
        Drain(machine, card);
        Text(card).Should().Be("HELLO\r\n42\r\n");
        Encoding.UTF8.GetString(TakePages(card, "TXT")).Trim().Should().Be("HELLO\n42");
    }

    /// <summary>
    ///  A DMP-100 on the card feeds the paper after the card's carriage return and its line feed, until Control-I K
    ///  leaves the line feeds out.
    /// </summary>
    [TestMethod]
    public void PrintsTextOnADmp100()
    {
        Apple2Machine machine = Machine();
        Apple2GrapplerCard card = Install(machine, "dmp100", speed: "full");
        Prompt(machine);
        Type(machine, "10 PR#1:PRINT \"HELLO\":PRINT 6*7:PRINT CHR$(9);\"K\";:PRINT \"A\":PRINT \"B\":PR#0\rRUN\r");
        Drain(machine, card);
        Encoding.UTF8.GetString(TakePages(card, "TXT")).Trim().Should().Be("HELLO\n\n42\n\nA\nB");
    }

    // Takes the paper out of a card's printer, and gets everything it has printed.
    private static byte[] TakePages(Apple2GrapplerCard card, string format)
    {
        (card.Port.Printer as IPagePrinter)?.TakePaper();
        return card.Port.Device.TakeContents(format);
    }

    // The steps the printer's paper moves by, to the inch.
    private static int StepsPerInch(string id) => id == "gemini10x" ? 144 : 216;

    private static string Text(Apple2GrapplerCard card) => Encoding.Latin1.GetString(card.Port.Device.Held);

    private static string Spaces(int count) => new(' ', count);

    // The 40-column screen's text.
    private static string Screen(Apple2Machine machine) => string.Join(
        '\n',
        Enumerable.Range(0, 24).Select(row => new string(
        [
            .. Enumerable.Range(0, 40).Select(column =>
                (char)(machine.Bus.Peek((ushort)(0x0400 + ((row & 7) << 7) + ((row >> 3) * 40) + column)) & 0x7F))
        ])));

    // Calls a Pascal 1.1 entry of slot 1's card by its offset, with X and Y as Pascal passes them.
    private static ProcessorRegisters Pascal(Apple2Machine machine, int entry, byte a = 0)
    {
        ushort address = (ushort)(0xC100 | machine.Bus.Peek((ushort)(0xC100 + entry)));
        return Call(machine, [0xA2, 0xC1, 0xA0, 0x10, 0xA9, a, 0x20, (byte)address, (byte)(address >> 8)]);
    }

    // Runs code from page 3 until its end.
    private static ProcessorRegisters Call(Apple2Machine machine, byte[] code)
    {
        for (int i = 0; i < code.Length; i++) { machine.Bus.SetRam(auxiliary: false, (ushort)(Caller + i), code[i]); }
        for (int i = 0; i < 20 && !machine.Processor.IsInstructionBoundary; i++) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = Caller, StackPointer = 0xFF };
        for (int i = 0; i < 1_000_000; i++)
        {
            if (machine.Processor.IsInstructionBoundary && machine.Processor.Registers.ProgramCounter == Caller + code.Length)
            {
                return machine.Processor.Registers;
            }

            machine.StepCycle();
        }

        throw new AssertFailedException("The code does not end.");
    }
}
