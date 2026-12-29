// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Retrocore.Hosting;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The launches' printers: the <c>printer</c> option, and what the machines' own software prints on one.
/// </summary>
[TestClass]
public partial class LaunchPrinterTests
{
    // What the message for a printer that isn't one names, on a machine with a parallel port.
    private const string Parallel = "mx80, fx80, jx80, fx850, gemini10x, ml80, ml82a, ml83a, centronics779 or dmp100";

    /// <summary>
    ///  The option puts one of the printers on the port, at its own speed or at once, and its row in the
    ///  hardware list; without it the port writes what it is sent.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("trs80-model1")]
    [DataRow("kaypro2")]
    [DataRow("atarist")]
    public void ConnectsTheOptionsPrinter(string machine)
    {
        (HardwareRow row, ParallelPort port) = Launch([]);
        row.Value.Should().Be("none");
        port.Printer.Should().BeNull();

        (row, port) = Launch(new() { ["printer"] = "mx80" });
        row.Value.Should().Be("Epson MX-80");
        row.Devices.Should().Equal("printer");
        Mx80Printer printer = port.Printer.Should().BeOfType<Mx80Printer>().Which;
        printer.IsInstant.Should().BeFalse();
        port.Device.Should().BeSameAs(printer.Device);

        (_, port) = Launch(new() { ["printer"] = "mx80", ["printerSpeed"] = "full" });
        port.Printer.Should().BeOfType<Mx80Printer>().Which.IsInstant.Should().BeTrue();
        port.Printer.Should().BeOfType<Mx80Printer>().Which.KeepsLines.Should().BeFalse();

        (row, port) = Launch(new() { ["printer"] = "fx80", ["printerSpeed"] = "full", ["printerLayout"] = "printed" });
        row.Value.Should().Be("Epson FX-80");
        FxPrinter fx = port.Printer.Should().BeOfType<FxPrinter>().Which;
        fx.IsInstant.Should().BeTrue();
        fx.KeepsLines.Should().BeTrue();
        Launch(new() { ["printer"] = "jx80" }).Row.Value.Should().Be("Epson JX-80");
        Launch(new() { ["printer"] = "fx850" }).Row.Value.Should().Be("Epson FX-850");
        (row, port) = Launch(new() { ["printer"] = "centronics779" });
        row.Value.Should().Be("Centronics 779");
        port.Printer.Should().BeOfType<Centronics779Printer>().Which.Density.Should().Be(10);
        (_, port) = Launch(new()
        {
            ["printer"] = "centronics779",
            ["printerDensity"] = 16.5,
            ["printerSpeed"] = "full",
            ["printerLayout"] = "printed"
        });

        Centronics779Printer centronics = port.Printer.Should().BeOfType<Centronics779Printer>().Which;
        centronics.Density.Should().Be(16.5);
        centronics.IsInstant.Should().BeTrue();
        centronics.KeepsLines.Should().BeTrue();

        (row, port) = Launch(new()
        {
            ["printer"] = "dmp100",
            ["printerSpeed"] = "full",
            ["printerLayout"] = "printed"
        });

        row.Value.Should().Be("Radio Shack DMP-100");
        Dmp100Printer dmp = port.Printer.Should().BeOfType<Dmp100Printer>().Which;
        dmp.IsInstant.Should().BeTrue();
        dmp.KeepsLines.Should().BeTrue();

        (row, port) = Launch(new() { ["printer"] = "gemini10x", ["printerLayout"] = "printed" });
        row.Value.Should().Be("Star Gemini-10X");
        GeminiPrinter star = port.Printer.Should().BeOfType<GeminiPrinter>().Which;
        star.IsInstant.Should().BeFalse();
        star.KeepsLines.Should().BeTrue();

        (row, port) = Launch(new() { ["printer"] = "ml80", ["printerSpeed"] = "full", ["printerLayout"] = "printed" });
        row.Value.Should().Be("Okidata Microline 80");
        Microline80Printer microline = port.Printer.Should().BeOfType<Microline80Printer>().Which;
        microline.IsInstant.Should().BeTrue();
        microline.KeepsLines.Should().BeTrue();
        (row, port) = Launch(new() { ["printer"] = "ml82a", ["printerLayout"] = "printed" });
        row.Value.Should().Be("Okidata Microline 82A");
        Microline82Printer ml82A = port.Printer.Should().BeOfType<Microline82Printer>().Which;
        ml82A.IsInstant.Should().BeFalse();
        ml82A.KeepsLines.Should().BeTrue();
        Launch(new() { ["printer"] = "ml83a" }).Row.Value.Should().Be("Okidata Microline 83A");

        Refuses(new() { ["printer"] = "daisy" }, $"printer must be none, {Parallel}.");
        Refuses(new() { ["printerSpeed"] = "fast" }, "printerSpeed must be real or full.");
        Refuses(new() { ["printerLayout"] = "wide" }, "printerLayout must be flowing or printed.");
        Refuses(new() { ["printerDensity"] = 17 }, "printerDensity must be from 10 to 16.5.");
        (_, port) = Launch(new() { ["printer"] = "mx80", ["printerLayout"] = "printed" });
        Mx80Printer mx80 = port.Printer.Should().BeOfType<Mx80Printer>().Which;
        (mx80.KeepsLines, mx80.EmbedsCompleteFonts).Should().Be((true, false));
        (_, port) = Launch(new() { ["printer"] = "fx80", ["printerFonts"] = "complete" });
        port.Printer.Should().BeOfType<FxPrinter>().Which.EmbedsCompleteFonts.Should().BeTrue();
        Refuses(new() { ["printerFonts"] = "all" }, "printerFonts must be used or complete.");

        void Refuses(JsonObject args, string message) =>
            ((Action)(() => Launch(args))).Should().Throw<ArgumentException>().WithMessage(message);

        (HardwareRow Row, ParallelPort Port) Launch(JsonObject args)
        {
            args["machine"] = machine;
            args["diskController"] = false;
            switch (machine)
            {
                case "kaypro2":
                    KayproDebugTarget kaypro = KayproDebugTarget.Launch(args);
                    return (Row(kaypro), kaypro.Machine.Bus.PrinterPort);
                case "atarist":
                    StDebugTarget st = StDebugTarget.Launch(args);
                    return (Row(st), st.Machine.Bus.Ports.PrinterPort);
                default:
                    Trs80DebugTarget trs80 = Trs80DebugTarget.Launch(args);
                    return (Row(trs80), trs80.Machine.Bus.PrinterPort);
            }
        }

        static HardwareRow Row(DebugTargetBase target) => target.Hardware().Single(row => row.Id == "printer");
    }

    /// <summary>
    ///  Every other machine that has a place for a printer takes one too, as its only device of that name and with its
    ///  name in the row, and has none without the option.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("trs80-model2")]
    [DataRow("trs80-model3")]
    [DataRow("trs80-model4")]
    [DataRow("trs80-model100")]
    [DataRow("coco")]
    [DataRow("dragon")]
    [DataRow("atari800")]
    [DataRow("bbc")]
    [DataRow("ti99-4a")]
    [DataRow("apple2gs")]
    [DataRow("imsai")]
    [DataRow("altair")]
    [DataRow("msx")]
    [DataRow("cpc")]
    [DataRow("ibmpc")]
    [DataRow("pcjr")]
    [DataRow("tandy1000")]
    public void EveryMachineTakesAPrinter(string machine)
    {
        Value([]).Should().Be("none");
        Value(new() { ["printer"] = "none" }).Should().Be("none");
        Value(new() { ["printer"] = "fx80", ["printerLayout"] = "printed" }).Should().StartWith("Epson FX-80");
        ((Action)(() => Value(new() { ["printer"] = "daisy" }))).Should().Throw<ArgumentException>()
            .WithMessage("printer must be none, mx80, fx80, jx80, fx850*");

        // Only an Apple's port is for an ImageWriter.
        Func<string> imageWriter = () => Value(new() { ["printer"] = "imagewriter2", ["printerLayout"] = "printed" });
        if (machine == "apple2gs")
        {
            imageWriter().Should().Be("ImageWriter II");
        }
        else
        {
            imageWriter.Should().Throw<ArgumentException>().WithMessage($"printer must be none, {Parallel}.");
        }

        string Value(JsonObject args)
        {
            args["machine"] = machine;
            args["controllers"] = false;
            if (machine.StartsWith("trs80", StringComparison.Ordinal)) { args["roms"] = "sdk"; }
            DebugTargetBase target = machine switch
            {
                "trs80-model2" => Trs80Model2DebugTarget.Launch(args),
                "trs80-model3" or "trs80-model4" => Trs80Model3DebugTarget.Launch(args),
                "trs80-model100" => Trs80Model100DebugTarget.Launch(args),
                "coco" or "dragon" => CocoDebugTarget.Launch(args),
                "atari800" => AtariDebugTarget.Launch(args),
                "bbc" => BbcDebugTarget.Launch(args),
                "ti99-4a" => Ti99DebugTarget.Launch(args),
                "apple2gs" => Apple2gsDebugTarget.Launch(args),
                "altair" => AltairDebugTarget.Launch(args),
                "msx" => MsxDebugTargetTests.LaunchWith(args),
                "cpc" => CpcDebugTargetTests.LaunchWith(args),
                "ibmpc" => PcDebugTargetTests.LaunchWith(args),
                "pcjr" => PcjrDebugTargetTests.LaunchWith(args),
                "tandy1000" => Tandy1000DebugTargetTests.LaunchWith(args),
                _ => ImsaiDebugTarget.Launch(args)
            };

            HardwareRow printer = target.Hardware().Single(row => row.Id == "printer");
            if (printer.Value != "none")
            {
                OutputDevice device = target.Devices.Installed.OfType<OutputDevice>().Single(candidate => candidate.Id == "printer");
                device.Job.Should().BeOfType<PrinterJob>().Which.KeepsLines.Should().BeTrue();
                printer.Devices.Should().Equal("printer");
            }

            return printer.Value;
        }
    }

    /// <summary>
    ///  Commodore's machines take Commodore's printers, on the serial bus as device 4 or 5, and the others don't.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("vic20")]
    [DataRow("c64")]
    [DataRow("c128")]
    public void CommodoresTakeTheSerialBusPrinters(string machine)
    {
        Launch([]).Row.Value.Should().Be("none");
        JsonObject options = new() { ["printer"] = "mps801", ["printerLayout"] = "printed" };
        (HardwareRow row, OutputDevice? device) = Launch(options);
        row.Value.Should().Be("Commodore MPS-801");
        row.Description.Should().StartWith("On the serial bus as device 4.");
        row.Devices.Should().Equal("printer");
        device?.Job.Should().BeOfType<PrinterJob>().Which.KeepsLines.Should().BeTrue();
        Launch(new() { ["printer"] = "mps802" }).Row.Value.Should().Be("Commodore MPS-802");
        row = Launch(new() { ["printer"] = "mps803", ["printerUnit"] = 5, ["printerSpeed"] = "full" }).Row;
        row.Value.Should().Be("Commodore MPS-803");
        row.Description.Should().StartWith("On the serial bus as device 5.");

        Refuses(new() { ["printer"] = "mx80" }, "printer must be none, mps801, mps802 or mps803.");
        Refuses(new() { ["printer"] = "mps801", ["printerUnit"] = 8 }, "printerUnit must be 4 or 5.");

        void Refuses(JsonObject args, string message) =>
            ((Action)(() => Launch(args))).Should().Throw<ArgumentException>().WithMessage(message);

        (HardwareRow Row, OutputDevice? Device) Launch(JsonObject args)
        {
            args["machine"] = machine;
            args["roms"] = "sdk";
            args["sound"] = "off";
            using DebugTargetBase target = machine switch
            {
                "vic20" => Vic20DebugTarget.Launch(args),
                "c64" => C64DebugTarget.Launch(args),
                _ => C128DebugTarget.Launch(args)
            };

            return (
                target.Hardware().Single(row => row.Id == "printer"),
                target.Devices.Installed.OfType<OutputDevice>().SingleOrDefault(candidate => candidate.Id == "printer"));
        }
    }

    /// <summary>
    ///  The DMP-100 has a serial port of its own, and an Epson has a board for one.
    /// </summary>
    [TestMethod]
    public void PrinterIsOnItsOwnSerialPort()
    {
        Description("dmp100").Should().StartWith("On the serial I/O port. Its pages");
        Description("mx80").Should().StartWith("On the serial I/O port, through a serial interface.");

        static string Description(string printer) =>
            CocoDebugTarget.Launch(new() { ["machine"] = "coco", ["controllers"] = false, ["printer"] = printer })
                .Hardware().Single(row => row.Id == "printer").Description;
    }

    /// <summary>
    ///  A launch that has no port for the printer says what it needs.
    /// </summary>
    [TestMethod]
    public void PrinterNeedsItsPort()
    {
        Refuses(BbcDebugTarget.Launch, new() { ["model"] = "bbca" }, "A printer needs a Model B*");
        Refuses(ImsaiDebugTarget.Launch, new() { ["linePrinter"] = false }, "A printer needs linePrinter*");
        Refuses(Altair, new() { ["linePrinter"] = false }, "A printer needs linePrinter*");
        Refuses(Altair, new() { ["printerLineFeeds"] = "both" }, "printerLineFeeds must be*");
        Refuses(Ti99DebugTarget.Launch, new() { ["rs232Card"] = false }, "A printer needs rs232Card*");

        static DebugTargetBase Altair(JsonObject args) => AltairDebugTarget.Launch(args);

        static void Refuses(Func<JsonObject, DebugTargetBase> launch, JsonObject args, string message)
        {
            args["printer"] = "mx80";
            launch.Invoking(call => call(args)).Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  A Model I has its printer port in the Expansion Interface, so without one it takes no printer.
    /// </summary>
    [TestMethod]
    public void ModelIPrintsThroughItsExpansionInterface()
    {
        JsonObject args = new()
        {
            ["expansionInterface"] = false,
            ["diskController"] = false,
            ["ramKilobytes"] = 16,
            ["printer"] = "mx80"
        };

        ((Action)(() => Trs80DebugTarget.Launch(args))).Should().Throw<ArgumentException>()
            .WithMessage("A printer needs the Expansion Interface*");

        args["printer"] = "none";
        Trs80DebugTarget.Launch(args).Hardware().Should().NotContain(row => row.Id == "printer");
    }

    /// <summary>
    ///  Level II prints with LPRINT and lists with LLIST. It ends its lines with a carriage return alone, and the
    ///  printer feeds the paper for it.
    /// </summary>
    [TestMethod]
    public void LevelTwoListsOnThePrinter()
    {
        Trs80DebugTarget target = Trs80DebugTarget.Launch(new()
        {
            ["diskController"] = false,
            ["printer"] = "mx80",
            ["printerSpeed"] = "full"
        });

        Trs80Machine machine = target.Machine;
        machine.Run(Trs80Timing.ClockHertz);
        Type("\r");
        machine.Run(3 * Trs80Timing.ClockHertz);
        Type("10 LPRINT \"MX\"\rLLIST\rRUN\rLPRINT CHR$(12)\r");
        machine.Run(2 * Trs80Timing.ClockHertz);
        string document = Encoding.Latin1.GetString(machine.Bus.Printer.TakeContents("PDF"));
        IEnumerable<string> lines = Text().Matches(document).GroupBy(match => match.Groups["row"].Value).Select(
            line => string.Concat(line.Select(
                match => Encoding.Latin1.GetString(Convert.FromHexString(match.Groups["codes"].Value)))));

        lines.Should().Equal("10 LPRINT \"MX\"", "MX");

        void Type(string keys)
        {
            foreach (char key in keys) { machine.Bus.Keyboard.Type((byte)key); }
            while (machine.Bus.Keyboard.IsTyping) { machine.Run(1000); }
        }
    }

    /// <summary>
    ///  Fast follows serial progress at 50 baud, but not a queue whose receiver has not started or has stopped.
    /// </summary>
    /// <param name="stall">Whether the receiver stops after the first byte.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FastPrintPacesSerialProgressButNotStalledSends(bool stall)
    {
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["superSerialCards"] = new JsonArray(new JsonObject { ["slot"] = 2 })
        });

        MediaSpeedPolicy pacing = new(target) { FastPrint = true };
        OutputDevice port = target.Devices.Installed.OfType<OutputDevice>().Single(device => device.Input is not null);
        ISerialInput input = port.Input ?? throw new AssertFailedException("No serial sender.");
        input.Send("HI"u8);
        pacing.Accelerated.Should().BeFalse("enqueueing is not receiver progress");
        target.RunCycles(target.ClockHertz / 2);
        input.Pending.Should().Be(2);
        pacing.Accelerated.Should().BeFalse("the receiver is still disabled");

        var bus = target.Machine.Bus;
        bus.Write(0xC0AB, 0x91); // Slot 2: 50 baud, internal receive clock, 8 data bits and two stop bits.
        bus.Write(0xC0AA, 0x0B);
        target.RunCycles(1_000);
        input.Pending.Should().Be(1);
        pacing.Accelerated.Should().BeTrue("the receiver took the first byte");
        port.Activity.Should().Be(DeviceActivity.Idle);

        if (!stall) { bus.Read(0xC0A8).Should().Be((byte)'H'); }
        target.RunCycles(target.ClockHertz / 5);
        input.Pending.Should().Be(1);
        pacing.Accelerated.Should().BeTrue("the hold covers the gap between 50-baud characters");

        target.RunCycles((target.ClockHertz / 20) + 1_000);
        input.Pending.Should().Be(stall ? 1 : 0);
        pacing.Accelerated.Should().Be(!stall);
        if (!stall) { bus.Read(0xC0A8).Should().Be((byte)'I'); }
        target.RunCycles(target.ClockHertz / 2);
        pacing.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  Level II prints on the printer that Radio Shack sold for it, at the printer's own speed, as its manual says: a
    ///  line feed is sent as a carriage return, so one at the start of the list is ignored, as an <c>LPRINT</c> of
    ///  nothing is, and code 11 is as many line feeds as the page has left.
    /// </summary>
    [TestMethod]
    public void LevelTwoPrintsOnItsLinePrinter()
    {
        Trs80DebugTarget target = Trs80DebugTarget.Launch(new()
        {
            ["diskController"] = false,
            ["printer"] = "centronics779"
        });

        Trs80Machine machine = target.Machine;
        machine.Run(Trs80Timing.ClockHertz);
        Type("\r");
        machine.Run(3 * Trs80Timing.ClockHertz);

        // Keys pressed while BASIC waits for the printer are lost.
        Print("LPRINT \"LINE ONE\";CHR$(10);\"LINE TWO\"");
        Print("LPRINT");
        Print("LPRINT CHR$(10);\"THREE\"");
        Print("LPRINT CHR$(11);\"TOP OF FORM\"");
        machine.Bus.PrinterPort.Printer.Should().BeAssignableTo<IPagePrinter>().Which.TakePaper();
        string[] pages = Encoding.UTF8.GetString(machine.Bus.Printer.TakeContents("TXT")).Split('\f');
        pages[0].Trim('\n').Should().Be("LINE ONE\nLINE TWO\nTHREE");
        pages[1].Trim('\n').Should().Be("TOP OF FORM");

        // Of the page's 67 lines, BASIC has counted five carriage returns, the two ignored ones among them.
        machine.Bus.Printer.TakeContents("PRN").Count(character => character == '\n').Should().Be(62);

        void Print(string command)
        {
            Type(command + "\r");
            machine.Run(6 * Trs80Timing.ClockHertz);
        }

        void Type(string keys)
        {
            foreach (char key in keys) { machine.Bus.Keyboard.Type((byte)key); }
            while (machine.Bus.Keyboard.IsTyping) { machine.Run(1000); }
        }
    }

    /// <summary>
    ///  TOS 1.04 prints its screen on an Epson, once its settings say that the printer is one, in lines of
    ///  <c>ESC L</c>'s dots.
    /// </summary>
    [TestMethod]
    public void TosPrintsItsScreen()
    {
        // TOS's own copy of the Install Printer settings, whose lowest three bits are 4 for an Epson, and the variable
        // whose 0 asks the next vertical blank for the picture.
        const int PrinterSettings = 0xEAC;
        const int PrintCount = 0x4EE;

        // How much of the picture is compared: the menu bar and the disks' icons. TOS takes a second for each 8 rows.
        const int Rows = 64;
        StMachine machine = StRoms.LoadMachineOrSkip("tos104.bin", StMonitor.Monochrome);
        ParallelPort port = machine.Bus.Ports.PrinterPort;
        Mx80Printer printer = new(port.TicksPerSecond, "a test") { IsInstant = true };
        port.Connect(printer);
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "Test", "ST");
        ulong time = 6 * StMachine.ClocksPerSecond;
        machine.RunTo(time);
        Span<byte> ram = machine.Bus.MemoryController.Ram;
        byte[] screen = ram.Slice((int)machine.Bus.MemoryController.VideoBase, Rows * 80).ToArray();
        ram[PrinterSettings + 1] = 4;
        ram.Slice(PrintCount, 2).Clear();
        machine.RunTo(time + (12 * StMachine.ClocksPerSecond));

        // The rest of the picture that it is in, and the paper to its end.
        printer.Advance(port.TicksPerSecond);
        byte[] end = [.. new byte[960], (byte)'\r', 0x1B, (byte)'@', (byte)'\f'];
        foreach (byte value in end)
        {
            printer.Strobe(value);
            printer.Advance(port.TicksPerSecond / 1000);
            printer.Advance(port.TicksPerSecond / 1000);
        }

        printer.Advance(port.TicksPerSecond);
        // A ninth of an inch for each 8 rows, and three dots for every two of the screen's: the second is there twice.
        EpsonPage page = new(PdfPages.Read(printer.Device.TakeContents("PDF"))[0]);
        for (int row = 0; row < Rows; row++)
        {
            string dots = page.Row(row / 8 * 24, row % 8).PadRight(960, '.');
            string expected = string.Concat(Enumerable.Range(0, 960).Select(
                dot => (screen[(row * 80) + (Column(dot) / 8)] & (0x80 >> (Column(dot) % 8))) != 0 ? '#' : '.'));

            dots.Should().Be(expected, $"in row {row}");
        }

        static int Column(int dot) => (dot / 3 * 2) + Math.Min(dot % 3, 1);
    }

    [GeneratedRegex(@"(?<row>\S+) Tm <(?<codes>[0-9A-F]+)> Tj")]
    private static partial Regex Text();
}
