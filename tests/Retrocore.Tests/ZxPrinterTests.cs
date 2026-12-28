// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.Zx81;

namespace Retrocore.Tests;

/// <summary>
///  The ZX Printer: its port, its belt's times, and what the ZX81's and Spectrum's ROMs print on it.
/// </summary>
[TestClass]
public sealed class ZxPrinterTests
{
    // Ticks of a microsecond, so that times are Sinclair's appendix's.
    private const int TicksPerSecond = 1_000_000;

    private const byte Power = 0x80;
    private const byte Stop = 0x04;
    private const byte Slow = 0x02;
    private const byte OnPaper = 0x80;
    private const byte DotDue = 0x01;
    private const byte Undriven = 0x3E;

    /// <summary>
    ///  A stylus comes onto the paper every 48 ms and is on it for 32, with a pulse for a dot every 120 µs. The latches
    ///  stay until the port is written.
    /// </summary>
    [TestMethod]
    public void TheBeltHasSinclairsTimes()
    {
        ZxPrinter printer = new(TicksPerSecond);
        printer.Read().Should().Be(Undriven, "bit 6 says that it is there");
        Run(printer, 100_000);
        printer.Read().Should().Be(Undriven, "the motor is off");
        printer.Write(0);
        RunUntil(printer, OnPaper).Should().BeInRange(15_990, 16_010);
        RunUntil(printer, DotDue).Should().BeLessThan(60);
        printer.Read().Should().Be(Undriven | OnPaper | DotDue);
        printer.Write(0);
        printer.Read().Should().Be(Undriven);
        RunUntil(printer, DotDue).Should().Be(120);
        printer.Write(0);
        RunUntil(printer, OnPaper).Should().BeInRange(47_800, 47_900);
    }

    /// <summary>
    ///  The motor stops only when the stylus is off the paper, and it goes on slowly until then. With power, the stylus
    ///  seems to be on the paper beside it too, and the motor doesn't stop.
    /// </summary>
    [TestMethod]
    public void TheMotorStopsOffThePaper()
    {
        ZxPrinter printer = new(TicksPerSecond);
        printer.Write(0);
        RunUntil(printer, OnPaper);
        printer.Write(Stop);
        int ticks = 0;
        for (; printer.IsRunning; ticks++) { printer.Tick(); }
        ticks.Should().BeInRange(170_000, 175_000, "each of the disc's pulses takes 326 µs instead of 60");
        printer.HeadPosition.Should().Be(17, "the row is printed");

        printer.Write(Power | Stop);
        printer.Read().Should().Be(Undriven | OnPaper);
        Run(printer, 1_000_000);
        printer.IsRunning.Should().BeTrue();
        printer.Write(Stop | Slow);
        Run(printer, 200_000);
        printer.IsRunning.Should().BeFalse();
    }

    /// <summary>
    ///  Dots are where the computer had the power on, rows join, and a file of the rows prints them again.
    /// </summary>
    /// <param name="isInstant">Whether the printer is as fast as the computer.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RowsAreAsTheyAreSent(bool isInstant)
    {
        byte[] rows = new byte[32 * 40];
        new Random(81).NextBytes(rows);
        ZxPrinter printer = new(TicksPerSecond) { IsInstant = isInstant };
        printer.Write(0);
        for (int row = 0; row < 40; row++)
        {
            Wait(OnPaper);
            for (int dot = 0; dot < ZxPrinter.RowDots; dot++)
            {
                Wait(DotDue);
                printer.Write((rows[(row * 32) + (dot >> 3)] & (0x80 >> (dot & 7))) != 0 ? Power : (byte)0);
            }

            Wait(DotDue);
            printer.Write(0);
        }

        printer.Write(Stop);
        Run(printer, 200_000);
        printer.IsPrinting.Should().BeFalse();
        printer.Device.Job.Should().BeOfType<PrinterJob>().Which.Save("prn").Should().Equal(rows);

        List<PrintedSheet> sheets = [];
        IPagePrinter again = ZxPrinter.Create(sheets.Add);
        again.Print(rows);
        again.TakePaper();
        sheets.Should().ContainSingle();
        int black = rows.Sum(value => int.PopCount(value));
        sheets[0].Strikes.Should().HaveCount(black).And.OnlyContain(strike => strike.IsPicture);
        sheets[0].Strikes.Max(strike => strike.Row).Should().Be((16 + 39) * 4);

        void Wait(byte bit)
        {
            for (int tick = 0; (printer.Read() & bit) == 0; tick++)
            {
                tick.Should().BeLessThan(50_000);
                Run(printer, 5);
            }
        }
    }

    /// <summary>
    ///  A roll is cut into sheets of 71 lines of text, which come out when the printer has stopped for a second.
    /// </summary>
    [TestMethod]
    public void TheRollIsCutBetweenLines()
    {
        ZxPrinter printer = new(TicksPerSecond);
        printer.Paper.SheetSteps.Should().Be(71 * 8);
        printer.Print(new byte[32 * 600]);
        printer.HeadPosition.Should().Be(616);
        Run(printer, 999_000);
        printer.HeadPosition.Should().Be(616);
        Run(printer, 2_000);
        printer.HeadPosition.Should().Be(616 - 568);
        PrinterJob job = printer.Device.Job.Should().BeOfType<PrinterJob>().Subject;
        job.Save("txt").Should().Equal(job.Save("prn"), "it has no text");
        job.Save("pdf")[..4].Should().Equal("%PDF"u8.ToArray());
    }

    /// <summary>
    ///  <c>LPRINT</c> and <c>COPY</c> on a ZX81, each 8K ROM, print the characters of its own font.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="isInstant">Whether the printer is as fast as the computer.</param>
    [TestMethod]
    [DataRow(Zx81Model.Zx81, false)]
    [DataRow(Zx81Model.Zx81, true)]
    [DataRow(Zx81Model.Ts1000, false)]
    [DataRow(Zx81Model.Ts1500, false)]
    public void Zx81Prints(Zx81Model model, bool isInstant)
    {
        Zx81Machine machine = new(model, Zx81MameTraces.LoadRomsOrBuild(model), 16);
        ZxPrinter printer = new(Zx81Machine.ClockHertz) { IsInstant = isInstant };
        machine.AddPrinter(printer);
        using Zx81DebugTarget target = new(machine);
        target.Hardware().Single(row => row.Id == "printer").Value.Should().Be(ZxPrinter.Name);
        target.Boot(5);
        Start(target, "10 LPRINT \"HELLO\"\n");
        Finish(target.Boot, printer);
        byte[] rows = Rows(printer);
        rows.Should().HaveCount(32 * 8, "no row is lost and none is blank");
        Text(rows, 0, 5).Should().Equal("HELLO".SelectMany(letter => Glyph(letter - 'A' + 38)));

        // The screen but for its two lines at the bottom.
        Start(target, "10 PRINT \"COPY ME\"\n20 COPY\n");
        Finish(target.Boot, printer);
        rows = Rows(printer)[rows.Length..];
        rows.Should().HaveCount(32 * 8 * 22);
        Text(rows, 0, 4).Should().Equal("COPY".SelectMany(letter => Glyph(letter - 'A' + 38)));

        IEnumerable<byte> Glyph(int code) => machine.Bus.Rom.Slice(0x1E00 + (code * 8), 8).ToArray();
    }

    /// <summary>
    ///  <c>LPRINT</c> on a Spectrum prints the characters of its ROM's font, and <c>COPY</c> the screen's 176 rows.
    /// </summary>
    /// <param name="speed">The launch's <c>printerSpeed</c>.</param>
    [TestMethod]
    [DataRow("real")]
    [DataRow("full")]
    public void SpectrumPrints(string speed)
    {
        JsonObject args = new()
        {
            ["roms"] = "sdk",
            ["printer"] = "zxprinter",
            ["printerSpeed"] = speed,
            ["sound"] = "off",
            ["controllers"] = false
        };

        using SpectrumDebugTarget target = SpectrumDebugTarget.Launch(args);
        ZxPrinter printer = target.Machine.Bus.ZxPrinter ?? throw new AssertFailedException("It has no printer.");
        target.Devices.Installed.Should().Contain(printer.Device);
        target.Hardware().Single(row => row.Id == "printer").Value.Should().Be(ZxPrinter.Name);
        target.Boot(3);

        // To the last column of dots, which the ROM takes the power from at once.
        byte[] line = new byte[32 * 8];
        for (int row = 0; row < 8; row++)
        {
            for (int column = 0; column < 5; column++)
            {
                line[(row * 32) + column] = target.Peek((uint)(0x3C00 + ("Hello"[column] * 8) + row));
            }

            line[(row * 32) + 31] = 0xFF;
        }

        Start(target, "10 LPRINT \"Hello\";TAB 31;CHR$ 143\n");
        Finish(target.Boot, printer);
        Rows(printer).Should().Equal(line);
        Start(target, "10 PRINT \"Hello\";TAB 31;CHR$ 143\n20 COPY\n");
        Finish(target.Boot, printer);
        Rows(printer).Should().Equal([.. line, .. line, .. new byte[32 * (176 - 8)]]);
    }

    /// <summary>
    ///  At full speed too, a program may read the port more than once for a dot, and a sheet may start at its edge.
    /// </summary>
    [TestMethod]
    public void ReadsLoseNoDots()
    {
        ZxPrinter printer = new(TicksPerSecond) { IsInstant = true, StartsAtPerforation = true };
        printer.Write(0);
        while ((printer.Read() & OnPaper) == 0) { }
        for (int dot = 0; dot < ZxPrinter.RowDots; dot++)
        {
            while ((printer.Read() & DotDue) == 0) { }
            printer.Read();
            printer.Read();
            printer.Write((byte)(dot % 2 == 0 ? Power : 0));
        }

        printer.Write(Stop);
        Run(printer, 200_000);
        Rows(printer).Should().Equal(Enumerable.Repeat((byte)0xAA, 32));
        printer.HeadPosition.Should().Be(1);
    }

    /// <summary>
    ///  The launches connect it, and refuse the printers that the machines have no port for.
    /// </summary>
    [TestMethod]
    public void LaunchesConnectIt()
    {
        JsonObject args = new() { ["printer"] = "zxprinter" };
        using Zx81DebugTarget target = Zx81DebugTargetTests.LaunchWith(args);
        target.Hardware().Single(row => row.Id == "printer").Devices.Should().Equal("printer");
        target.Devices.Installed.OfType<OutputDevice>().Should().ContainSingle();
        using Zx81DebugTarget none = Zx81DebugTargetTests.LaunchWith([]);
        none.Hardware().Single(row => row.Id == "printer").Value.Should().Be("none");
        JsonObject parallel = new() { ["printer"] = "mx80" };
        ((Action)(() => Zx81DebugTargetTests.LaunchWith(parallel)))
            .Should().Throw<ArgumentException>().WithMessage("printer must be none or zxprinter.");

        JsonObject plus3 = new() { ["roms"] = "sdk", ["model"] = "plus3", ["printer"] = "zxprinter" };
        ((Action)(() => SpectrumDebugTarget.Launch(plus3)))
            .Should().Throw<ArgumentException>().WithMessage("printer must be none, mx80*");
    }

    private static byte[] Rows(ZxPrinter printer) =>
        printer.Device.Job.Should().BeOfType<PrinterJob>().Which.Save("prn");

    // A text line's characters, each with its eight rows.
    private static IEnumerable<byte> Text(byte[] rows, int line, int length) => Enumerable.Range(0, length)
        .SelectMany(column => Enumerable.Range(0, 8).Select(row => rows[(((line * 8) + row) * 32) + column]));

    // Writes a program and runs it.
    private static void Start(DebugTargetBase target, string text)
    {
        BasicDialect dialect = target.Basic ?? throw new AssertFailedException("It has no BASIC.");
        target.WriteBasicProgram(BasicProgram.Parse(text, dialect).Program ?? throw new AssertFailedException(text));
        foreach (int code in TypedText.Codes(target, "r\r", out _)) { target.Key(code).Should().BeTrue(); }
    }

    // Runs until the printer has started and stopped.
    private static void Finish(Action<double> run, ZxPrinter printer)
    {
        int before = 0;
        for (; !printer.IsRunning; before++)
        {
            before.Should().BeLessThan(400, "it starts");
            run(0.02);
        }

        for (int count = 0; printer.IsRunning; count++)
        {
            count.Should().BeLessThan(2_000, "it stops");
            run(0.02);
        }

        run(1);
    }

    private static void Run(ZxPrinter printer, int ticks)
    {
        for (int tick = 0; tick < ticks; tick++) { printer.Tick(); }
    }

    private static int RunUntil(ZxPrinter printer, byte bit)
    {
        int ticks = 0;
        for (; (printer.Read() & bit) == 0; ticks++)
        {
            ticks.Should().BeLessThan(TicksPerSecond);
            printer.Tick();
        }

        return ticks;
    }
}
