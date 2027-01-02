// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Chips.Teletype;

namespace Retrocore.Tests;

/// <summary>
///  The Teletype Model 33 that prints in place of a serial terminal's screen.
/// </summary>
/// <remarks>
///  <para>
///   The line's length, its automatic return and line feed, and the characters follow Teletype's Bulletin 310B, volume 1
///   (September 1974).
///  </para>
/// </remarks>
[TestClass]
public class Teletype33Tests
{
    /// <summary>
    ///  A 73rd character starts the next line, and a control character that the machine does not obey prints nothing.
    /// </summary>
    [TestMethod]
    public void ALineHas72Characters()
    {
        Teletype33 teletype = new();
        Print(teletype, new string('A', 72));
        teletype.Carriage.Should().Be(72);
        teletype.Lines.Should().Be(1);

        Print(teletype, "\u0007\u000CB");

        teletype.Carriage.Should().Be(1);
        teletype.Lines.Should().Be(2);
    }

    /// <summary>
    ///  Small letters print as capitals.
    /// </summary>
    [TestMethod]
    public void SmallLettersPrintAsCapitals()
    {
        Teletype33 small = new();
        Teletype33 capitals = new();
        Print(small, "hello");
        Print(capitals, "HELLO");

        Picture(small).AsSpan().SequenceEqual(Picture(capitals)).Should().BeTrue();
    }

    /// <summary>
    ///  A return without a line feed prints over the line: both characters show.
    /// </summary>
    [TestMethod]
    public void AReturnAlonePrintsOverTheLine()
    {
        Teletype33 both = new();
        Teletype33 first = new();
        Teletype33 second = new();
        Print(both, "O\r/");
        Print(first, "O");
        Print(second, "/");

        both.Lines.Should().Be(1);
        int darker = Ink(Picture(both));
        darker.Should().BeGreaterThan(Ink(Picture(first)));
        darker.Should().BeGreaterThan(Ink(Picture(second)));
    }

    /// <summary>
    ///  Looking back stops at the paper's start, keeps its place as more prints, and torn off paper is gone.
    /// </summary>
    [TestMethod]
    public void LookingBackKeepsItsPlace()
    {
        Teletype33 teletype = new();
        for (int line = 0; line < 100; line++) { Print(teletype, $"{line}\r\n"); }

        teletype.Look(10);
        byte[] before = Picture(teletype);
        Print(teletype, "MORE\r\n");
        teletype.Back.Should().Be(11);
        Picture(teletype).AsSpan().SequenceEqual(before).Should().BeTrue();

        teletype.Look(1000);
        teletype.Back.Should().BeInRange(1, teletype.Lines - 1);
        teletype.Look(-1000);
        teletype.Back.Should().Be(0);

        teletype.TearOff();
        teletype.Lines.Should().Be(1);
        teletype.Carriage.Should().Be(0);
        teletype.Look(10);
        teletype.Back.Should().Be(0, "there is no paper to look back at");
    }

    /// <summary>
    ///  An Altair's <c>terminal</c> is the glass one unless a launch asks for a Teletype, and only those names will do.
    /// </summary>
    [TestMethod]
    public void TheAltairsTerminalIsTheLaunchsChoice()
    {
        AltairDebugTarget glass = AltairDebugTarget.Launch([]);
        AltairDebugTarget paper = AltairDebugTarget.Launch(new JsonObject { ["terminal"] = "teletype" });

        glass.Devices.Requests.Should().NotContainKey("retro/paper");
        paper.Devices.Requests.Should().ContainKey("retro/paper");
        AltairTiming.CyclesPerCharacter(paper.Machine.Configuration.BaudRate).Should().Be(AltairTiming.ClockHertz / 10, "it prints 10 characters a second");
        paper.RenderVideo().Length.Should().Be(Teletype33.Width * Teletype33.Height * 4);

        Action unknown = () => AltairDebugTarget.Launch(new JsonObject { ["terminal"] = "asr33" });
        unknown.Should().Throw<ArgumentException>().WithMessage("*terminal*");
    }

    private static void Print(Teletype33 teletype, string text)
    {
        foreach (char character in text) { teletype.Print((byte)character); }
    }

    private static byte[] Picture(Teletype33 teletype)
    {
        byte[] pixels = new byte[Teletype33.Width * Teletype33.Height * 4];
        teletype.Render(pixels);
        return pixels;
    }

    // How dark the paper is: the dark body and its scale below it are the same in every picture but for the pointer.
    private static int Ink(byte[] pixels)
    {
        int ink = 0;
        for (int index = 0; index < Teletype33.Width * (Teletype33.Height - 50) * 4; index += 4)
        {
            ink += 255 - pixels[index];
        }

        return ink;
    }
}
