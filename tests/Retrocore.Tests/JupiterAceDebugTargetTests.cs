// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Tests;

/// <summary>
///  The Jupiter Ace as the debugger, VS Code and the Desktop launch it.
/// </summary>
[TestClass]
public class JupiterAceDebugTargetTests
{
    /// <summary>
    ///  The machine has its RAM or a pack's, and its hardware's rows.
    /// </summary>
    /// <param name="ram">The RAM in KB, or null for the default.</param>
    /// <param name="memory">Its memory row.</param>
    /// <param name="load">Where a program goes.</param>
    [TestMethod]
    [DataRow(null, "19 KB of RAM, 16 of them in a RAM pack", 0x6000)]
    [DataRow(3, "3 KB of RAM", 0x3E00)]
    [DataRow(51, "51 KB of RAM, 48 of them in a RAM pack", 0x6000)]
    public void Launches(int? ram, string memory, int load)
    {
        JsonObject args = [];
        if (ram is { } size) { args["ramKilobytes"] = size; }
        using JupiterAceDebugTarget target = LaunchWith(args);
        target.VideoSize.Should().Be((320, 288));
        target.DefaultLoadAddress.Should().Be(load);
        string[] rows = ["model", "rom", "memory", "cassette", "snapshot", "sound", "video"];
        target.Hardware().Select(row => row.Id).Should().Equal(rows);
        target.Hardware()[2].Value.Should().Be(memory);
        target.Hardware()[4].Value.Should().Be("none");
        target.Screens.Should().Equal("white", "green", "amber");
        JsonObject state = target.DisplayState(running: false);
        ((string?)state["machine"]).Should().Be("jupiterace");
        ((string?)state["model"]).Should().Be("Jupiter Ace");
        ((string?)state["sound"]).Should().Be("speaker");
        target.Requests["retro/sound"](new() { ["mode"] = "off" });
        ((string?)target.SoundState).Should().Be("off");
    }

    /// <summary>
    ///  RAM, a program's file or a ROM that isn't there is refused, and the ROM may be in the folder itself.
    /// </summary>
    [TestMethod]
    public void WrongArgumentsAreRefused()
    {
        Action ram = () => LaunchWith(new() { ["ramKilobytes"] = 16 });
        ram.Should().Throw<ArgumentException>().WithMessage("ramKilobytes must be 3, 19, 35 or 51, not 16.");
        Action file = () => LaunchWith(new() { ["executable"] = "game.sna" });
        file.Should().Throw<ArgumentException>().WithMessage("executable must be an .ace file.");

        string folder = Directory.CreateTempSubdirectory("retrocore-ace-").FullName;
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder };
            JupiterAceDebugTarget.MissingRoms(args).Should().NotBeNull();
            WriteRom(folder);
            JupiterAceDebugTarget.MissingRoms(args).Should().BeNull("the ROM may be in the folder itself");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program goes in the RAM that there is, across the pack's start too, and one anywhere else is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadInRam()
    {
        using JupiterAceDebugTarget packed = LaunchWith([]);
        packed.Load(0x3FFF, [7, 8]);
        (packed.Peek(0x3FFF), packed.Peek(0x4000)).Should().Be((7, 8));

        using JupiterAceDebugTarget target = LaunchWith(new() { ["ramKilobytes"] = 3 });
        target.Load(0x3FFF, [7]);
        target.Peek(0x3FFF).Should().Be(7);
        foreach ((int address, byte[] bytes) in (ReadOnlySpan<(int, byte[])>)[(0, [1]), (0x2400, [1]), (0x3FFF, [1, 2])])
        {
            Action load = () => target.Load(address, bytes);
            load.Should().Throw<ArgumentException>().WithMessage("A program goes in RAM, $3C00-$3FFF; *");
        }
    }

    /// <summary>
    ///  The Desktop has the machine, with a screen of 24 rows and sound, and types its pound sign.
    /// </summary>
    [TestMethod]
    public void TheDesktopRunsIt()
    {
        string folder = RomFolder();
        try
        {
            using MachineHost host = new(new() { ["machine"] = "jupiterace", ["romDirectory"] = folder });
            host.ScreenText().Split('\n').Should().HaveCount(24);
            host.HasSoundOption.Should().BeTrue();
            using JupiterAceDebugTarget target = LaunchWith([]);
            TypedText.Codes(target, "A\u00A3", out int skipped).Should().Equal('A', JupiterAceDebugTarget.Pound);
            skipped.Should().Be(0);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  On its own ROM, a program that a launch loads runs from what FORTH leaves it, and one that ends returns to
    ///  FORTH, whenever it was loaded. What is typed shows on the screen.
    /// </summary>
    /// <param name="pack">The RAM pack in KB.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(16)]
    [DataRow(48)]
    public void ProgramsRunOnTheRom(int pack)
    {
        JupiterAceRoms roms = JupiterAceMameTraces.LoadRomsOrBuild();
        foreach (double seconds in (ReadOnlySpan<double>)[1, 1.004, 1.008, 1.012, 1.016])
        {
            using JupiterAceDebugTarget target = new(new(roms, pack));
            target.Boot(seconds);

            // LD A,$2A, LD ($3F00),A, RET.
            target.Load(0x3E00, [0x3E, 0x2A, 0x32, 0x00, 0x3F, 0xC9]);
            target.LeaveForth();
            target.ProgramCounter = 0x3E00;
            target.Boot(0.1);
            target.Peek(0x3F00).Should().Be(0x2A, "the program ran");
            Type(target, "2 3 + . \u00A3\n");
            string text = Text(target);
            text.Should().Contain("5", "FORTH takes a line again after the program from {0} s", seconds);
            text.Should().Contain("\u00A3");
        }
    }

    /// <summary>
    ///  Types text, as a person would.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="text">The text.</param>
    internal static void Type(JupiterAceDebugTarget target, string text)
    {
        foreach (int code in TypedText.Codes(target, text, out _)) { target.Key(code).Should().BeTrue(); }
        for (int i = 0; i < 300 && target.Machine.Bus.Typing.Pending > 0; i++) { target.Boot(0.1); }
        target.Boot(0.5);
    }

    /// <summary>
    ///  Launches the machine on a ROM that loops.
    /// </summary>
    /// <param name="args">The launch's arguments, to which the ROM's folder is added.</param>
    /// <returns>The target.</returns>
    internal static JupiterAceDebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return JupiterAceDebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Makes a folder with a ROM that loops, in its set's folder.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-ace-").FullName;
        WriteRom(Directory.CreateDirectory(Path.Join(folder, "jupace")).FullName);
        return folder;
    }

    // DI, then JR to itself.
    private static void WriteRom(string folder)
    {
        const int Half = JupiterAceRoms.Size / 2;
        File.WriteAllBytes(Path.Join(folder, "rom-a.z1"), [0xF3, 0x18, 0xFE, .. new byte[Half - 3]]);
        File.WriteAllBytes(Path.Join(folder, "rom-b.z2"), new byte[Half]);
    }

    /// <summary>
    ///  Reads the screen's text, without the spaces at the ends of its lines.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The lines.</returns>
    internal static string Text(JupiterAceDebugTarget target) =>
        string.Join('\n', target.ReadTextSurface("visibleText")?.Rows.Select(row => row.TrimEnd()) ?? []).TrimEnd();
}
