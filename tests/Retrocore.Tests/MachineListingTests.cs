// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  A listing, printed from each machine on the printer that its launch connects, by the machine's own software and at the
///  printer's own speed: a character that is sent while it is busy is missing from the page.
/// </summary>
[TestClass]
public class MachineListingTests
{
    private const string First = "10 FOR I=1 TO 3";
    private const string Second = "20 PRINT \"LINE\";I";
    private const string Third = "30 NEXT I";

    /// <summary>
    ///  BASIC's listing is on the page, a line of it on a line.
    /// </summary>
    /// <param name="launch">The launch's machine, and its model after a slash.</param>
    /// <param name="answers">What starts BASIC, a key at a time.</param>
    /// <param name="list">The commands that print.</param>
    [TestMethod]
    [DataRow("trs80-model1", "\r", "LLIST\r")]
    [DataRow("trs80-model3", "\r\r", "LLIST\r")]
    [DataRow("trs80-model4", "\r\r", "LLIST\r")]
    [DataRow("trs80-model100", "\r", "LLIST\r")]
    [DataRow("coco/coco1", "", "LLIST\r")]
    [DataRow("coco/coco2", "", "LLIST\r")]
    [DataRow("coco/coco3", "", "LLIST\r")]
    [DataRow("dragon/dragon32", "", "LLIST\r")]
    [DataRow("atari800", "", "LIST \"P:\"\r")]
    [DataRow("bbc", "", "\u0002LIST\r\u0003")]
    [DataRow("ti99-4a", " 1", "LIST \"RS232\"\r")]
    public void ListsOnThePrinter(string launch, string answers, string list)
    {
        string[] names = launch.Split('/');
        JsonObject args = Arguments(names[0]);
        if (launch.StartsWith("trs80", StringComparison.Ordinal)) { args["diskController"] = false; }
        if (names.Length > 1) { args["model"] = names[1]; }
        DebugTargetBase target = Launch(args);
        Run(target, 5);
        foreach (char key in answers)
        {
            Type(target, key.ToString());
            Run(target, 2);
        }

        Type(target, $"{First}\r{Second}\r{Third}\r");
        Type(target, list);
        Run(target, 6);
        Lines(target).Where(line => line.Length != 0 && char.IsAsciiDigit(line[0])).Should().Equal(First, Second, Third);
    }

    /// <summary>
    ///  BASIC lists and underlines on Radio Shack's own printer, which feeds the paper by itself, by its parallel and its
    ///  serial port.
    /// </summary>
    /// <param name="launch">The launch's machine, and its model after a slash.</param>
    /// <param name="answers">What starts BASIC, a key at a time.</param>
    /// <param name="print">What prints, before its operands.</param>
    [TestMethod]
    [DataRow("trs80-model1", "\r", "LPRINT ")]
    [DataRow("trs80-model3", "\r\r", "LPRINT ")]
    [DataRow("coco/coco2", "", "PRINT#-2,")]
    public void ListsOnTheDmp100(string launch, string answers, string print)
    {
        string[] names = launch.Split('/');
        JsonObject args = Arguments(names[0]);
        args["printer"] = "dmp100";
        args["diskController"] = false;
        if (names.Length > 1) { args["model"] = names[1]; }
        DebugTargetBase target = Launch(args);
        Run(target, 5);
        foreach (char key in answers)
        {
            Type(target, key.ToString());
            Run(target, 2);
        }

        Type(target, $"{First}\r{Second}\r{Third}\rLLIST\r");
        Run(target, 6);
        Type(target, $"{print}CHR$(15);\"UNDER\";CHR$(14);\"LINE\"\r");
        Run(target, 4);
        string[] lines = [.. Lines(target).Where(line => line.Length != 0)];
        lines.Should().Equal(First, Second, Third, "UNDERLINE");
    }

    /// <summary>
    ///  Applesoft lists through the Apple IIgs's port 1. Its characters come with the eighth bit set, which the MX-80 has
    ///  italics for: <c>ESC =</c> has the printer clear it.
    /// </summary>
    [TestMethod]
    public void AppleIIgsLists()
    {
        Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(Arguments("apple2gs"));
        target.Machine.RunUntil("Check startup device!");
        target.Machine.Reset();
        target.Machine.RunUntil("\n]");
        Type(target, $"{First}\r{Second}\r{Third}\r");
        Type(target, "PR#1\rPRINT CHR$(27);\"=\"\rLIST\rPR#0\r");
        Run(target, 8);
        Lines(target).Select(line => line.Replace(" ", "")).Where(line => line.Length != 0 && char.IsAsciiDigit(line[0]))
            .Should().Equal(First.Replace(" ", ""), Second.Replace(" ", ""), Third.Replace(" ", ""));
    }

    /// <summary>
    ///  CP/M 1.31 prints on the IMSAI's LIF what it shows after ^P.
    /// </summary>
    [TestMethod]
    public void ImsaiPrintsADirectory()
    {
        JsonObject args = Arguments("imsai");
        args["disks"] = new JsonArray(Asset("imsai-disks", "imsai-cpm13.dsk"));
        args["switches"] = 0x8000;
        ImsaiDebugTarget target = ImsaiDebugTarget.Launch(args);
        target.Machine.FrontPanel.Run();
        Run(target, 30);
        Type(target, "\u0010DIR\r");
        Run(target, 20);
        string[] lines = [.. Lines(target).Where(line => line.Length != 0)];
        lines[..3].Should().Equal("DIR", "A: README   TXT", "A: SUBMIT   COM");
        lines[^2..].Should().Equal("A: R        COM", "A>");
        lines.Should().HaveCount(35);
    }

    /// <summary>
    ///  TRSDOS 2.0 prints a directory on the Model II, which it does only for a printer without a fault.
    /// </summary>
    [TestMethod]
    public void TrsdosPrintsADirectory()
    {
        Trs80Model2DebugTarget target = Model2("M2TRSDOS20A.imd");
        Type(target, "11/14/1986\r");
        Run(target, 2);
        Type(target, "00.00.00\r");
        Run(target, 5);
        Type(target, "DIR {PRT}\r");
        Run(target, 25);
        string[] lines = Lines(target);
        lines.Should().ContainMatch("DISK NAME:TRSDOS * DRIVE:0 *");
        lines.Should().ContainMatch("LPII * D?X0 *");
        lines.Should().Contain("**  285 FREE GRANULES IN    2 EXTENTS **");
    }

    /// <summary>
    ///  LS-DOS prints a directory on the Model II, as <c>DIR</c>'s <c>P</c> has it.
    /// </summary>
    [TestMethod]
    public void LsDosPrintsADirectory()
    {
        Trs80Model2DebugTarget target = Model2("M2LSDOS631.dmk");
        Type(target, "11/14/86\r");
        Run(target, 2);
        Type(target, "\r");
        Run(target, 10);
        Type(target, "DIR (P)\r");
        Run(target, 30);
        string[] lines = Lines(target);
        lines.Should().Contain("CLICK/FLT       P      EXEC   256     2  246      2.50K    1  28-Feb-90   3:41p");
        lines.Should().Contain("DOS/HLP         P      READ     1 21162  169     22.50K    2  28-Feb-90   4:17p");
    }

    private static Trs80Model2DebugTarget Model2(string disk)
    {
        JsonObject args = Arguments("trs80-model2");
        args["roms"] = "sdk";
        args["disks"] = new JsonArray(Asset("trs80-disks", disk));
        Trs80Model2DebugTarget target = Trs80Model2DebugTarget.Launch(args);
        Run(target, 15);
        return target;
    }

    private static string Asset(string folder, string name)
    {
        string path = Path.Join(ExternalTestData.Root, folder, name);
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        return path;
    }

    private static JsonObject Arguments(string machine) => new()
    {
        ["machine"] = machine,
        ["printer"] = "mx80",
        ["controllers"] = false,
        ["sound"] = "off"
    };

    private static DebugTargetBase Launch(JsonObject args) => args["machine"]?.GetValue<string>() switch
    {
        "trs80-model1" => Trs80DebugTarget.Launch(args),
        "trs80-model3" or "trs80-model4" => Trs80Model3DebugTarget.Launch(args),
        "trs80-model100" => Trs80Model100DebugTarget.Launch(args),
        "coco" or "dragon" => CocoDebugTarget.Launch(args),
        "atari800" => AtariDebugTarget.Launch(args),
        "bbc" => BbcDebugTarget.Launch(args),
        "ti99-4a" => Ti99DebugTarget.Launch(args),
        _ => throw new ArgumentException("No such machine.")
    };

    private static void Run(DebugTargetBase target, double seconds)
    {
        IMachineClock clock = target.Clock;
        ulong end = clock.Ticks + (ulong)(seconds * clock.TicksPerSecond.Hertz);
        while (clock.Ticks < end) { ((IMachine)clock).StepCycle(); }
    }

    private static void Type(DebugTargetBase target, string text)
    {
        foreach (char key in text)
        {
            ((IKeyboard)target.Clock).Type(key).Should().BeTrue();
            Run(target, key == '\r' ? 1 : 0.15);
        }
    }

    private static string[] Lines(DebugTargetBase target)
    {
        List<OutputDevice> outputs = [.. ((IMachine)target.Clock).Devices.OfType<OutputDevice>()];
        OutputDevice printer = outputs.Single(device => device.Id == "printer");
        outputs.Where(device => device != printer && device.Held.Length != 0).Select(device => device.Id)
            .Should().BeEmpty("the printer takes a port's characters in its own device's place");

        using MemoryStream file = new();
        printer.Attach(file, "listing.txt", "TXT");
        printer.Detach();
        return [.. Encoding.UTF8.GetString(file.ToArray()).ReplaceLineEndings("\n").Split('\n').Select(line => line.Trim())];
    }
}
