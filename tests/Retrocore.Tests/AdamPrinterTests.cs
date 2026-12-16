// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's printer: its 6801's firmware driving the mechanism.
/// </summary>
[TestClass]
public class AdamPrinterTests
{
    /// <summary>
    ///  With the self-test switch held, the firmware types its test pattern down the page, over and over; the page's
    ///  first line (the paper fed half a line as the firmware starts) is an escape, which leaves a blank, then the
    ///  characters from <c>!</c> to <c>_</c>. Ten seconds is long enough for the next line to have begun.
    /// </summary>
    [TestMethod]
    public void SelfTestTypesItsLine()
    {
        string rom = Path.Join(AdamMameTraces.RomDirectoryOrSkip(printer: true), "adam_prn", "printer.u2");
        AdamPrinter printer = new(File.ReadAllBytes(rom), new AdamNet()) { SelfTest = true };
        printer.Reset();
        for (int cycle = 0; cycle < 10_000_000; cycle++)
        {
            printer.StepCycle();
        }

        printer.Mechanism.Text.Should().StartWith(
            " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_\n");
    }

    /// <summary>
    ///  SmartWriter's PRINT, then its smart key VI (print the document), types what was typed at SmartWriter's left
    ///  margin, column 10, on the page's second line, and the printer's output takes it as the same text.
    /// </summary>
    [TestMethod]
    public void SmartWriterPrints()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRomsOrSkip(printer: true);
        AdamMachine machine = new(roms);
        AdamPrinter printer = machine.Bus.Printer ?? throw new InvalidOperationException("No printer.");
        machine.Devices.Should().Contain(printer.Output);
        Run(machine, 5);
        Type(machine, "HELLO");
        Run(machine, 1);
        Press(machine, AdamKey.Print);
        Run(machine, 3);
        Press(machine, AdamKey.SmartVI);
        Run(machine, 10);

        printer.Mechanism.Text.Split('\n').Should().Contain("         HELLO");
        Encoding.ASCII.GetString(printer.Output.Held).Should().Be("\r\n         HELLO");
    }

    // Types a key by itself, and waits for it to go up.
    private static void Press(AdamMachine machine, AdamKey key)
    {
        machine.Bus.Typing.Type(AdamTyping.KeyCodes + (int)key).Should().BeTrue();
        while (machine.Bus.Typing.IsActive)
        {
            Run(machine, 0.1);
        }
    }

    // Types the text, and waits for the last key to go up.
    private static void Type(AdamMachine machine, string text)
    {
        foreach (char c in text)
        {
            machine.Bus.Typing.Type(c).Should().BeTrue();
        }

        while (machine.Bus.Typing.IsActive)
        {
            Run(machine, 0.1);
        }
    }

    private static void Run(AdamMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * ColecoTiming.ClockHertz));
}
