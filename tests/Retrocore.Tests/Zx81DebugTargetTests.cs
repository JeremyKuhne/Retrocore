// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Zx81;

namespace Retrocore.Tests;

/// <summary>
///  The ZX80 and ZX81 as the debugger, VS Code and the Desktop launch them.
/// </summary>
[TestClass]
public class Zx81DebugTargetTests
{
    // Each model's set in MAME, its ROM's file there and the ROM's size.
    private static readonly (string Set, string File, int Size)[] s_roms =
    [
        ("zx81", "zx81b.rom", Zx81Roms.Zx81Size),
        ("zx80", "zx80.rom", Zx81Roms.Zx80Size),
        ("ts1000", "zx81a.rom", Zx81Roms.Zx81Size),
        ("ts1500", "d2364c_649.u2", Zx81Roms.Zx81Size)
    ];

    /// <summary>
    ///  Each model has its name, its RAM or a pack's, and its television's lines.
    /// </summary>
    /// <param name="model">The launch's model, or null for the default.</param>
    /// <param name="ram">The RAM in KB, or null for the default.</param>
    /// <param name="name">The model's name.</param>
    /// <param name="memory">Its memory row.</param>
    /// <param name="height">The frame's lines.</param>
    [TestMethod]
    [DataRow(null, null, "Sinclair ZX81", "16 KB of RAM, in a RAM pack", 288)]
    [DataRow("zx81", 1, "Sinclair ZX81", "1 KB of RAM", 288)]
    [DataRow("zx80", 1, "Sinclair ZX80", "1 KB of RAM", 288)]
    [DataRow("ts1000", 2, "Timex Sinclair 1000", "2 KB of RAM", 240)]
    [DataRow("ts1500", null, "Timex Sinclair 1500", "16 KB of RAM", 240)]
    public void ModelsLaunch(string? model, int? ram, string name, string memory, int height)
    {
        JsonObject args = [];
        if (model is not null) { args["model"] = model; }
        if (ram is { } size) { args["ramKilobytes"] = size; }
        using Zx81DebugTarget target = LaunchWith(args);
        target.VideoSize.Should().Be((320, height));
        target.DefaultLoadAddress.Should().Be(ram is null ? 0x6000 : 0x4200);
        string[] rows = ["model", "rom", "memory", "cassette", "program", "video", "printer"];
        target.Hardware().Select(row => row.Id).Should().Equal(rows);
        target.Hardware()[0].Name.Should().Be(name);
        target.Hardware()[2].Value.Should().Be(memory);
        target.Screens.Should().Equal("white", "green", "amber");
        JsonObject state = target.DisplayState(running: false);
        ((string?)state["machine"]).Should().Be("zx81");
        ((string?)state["model"]).Should().Be(name);
        state["sound"].Should().BeNull("it has no sound");
    }

    /// <summary>
    ///  A model, RAM or ROM that isn't there is refused, and the ROM may be in the folder itself.
    /// </summary>
    [TestMethod]
    public void WrongArgumentsAreRefused()
    {
        Action model = () => LaunchWith(new() { ["model"] = "ql" });
        model.Should().Throw<ArgumentException>().WithMessage("model must be zx81, zx80, ts1000 or ts1500, not ql.");
        Action ram = () => LaunchWith(new() { ["ramKilobytes"] = 48 });
        ram.Should().Throw<ArgumentException>().WithMessage("ramKilobytes must be 1 or 16, not 48.");
        Action small = () => LaunchWith(new() { ["model"] = "ts1500", ["ramKilobytes"] = 2 });
        small.Should().Throw<ArgumentException>().WithMessage("ramKilobytes must be 16, not 2.");

        string folder = Directory.CreateTempSubdirectory("retrocore-zx81-").FullName;
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder };
            Zx81DebugTarget.MissingRoms(args).Should().StartWith("zx81.rom is missing");
            File.WriteAllBytes(Path.Join(folder, "zx81.rom"), Rom(Zx81Roms.Zx81Size));
            Zx81DebugTarget.MissingRoms(args).Should().BeNull("an older ROM serves, and may be in the folder itself");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program goes in the RAM that there is, and one anywhere else is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadInRam()
    {
        using Zx81DebugTarget target = LaunchWith(new() { ["ramKilobytes"] = 1 });
        target.Load(0x43FF, [7]);
        target.Peek(0x43FF).Should().Be(7);
        foreach ((int address, byte[] bytes) in (ReadOnlySpan<(int, byte[])>)[(0, [1]), (0x43FF, [1, 2]), (0xC000, [1])])
        {
            Action load = () => target.Load(address, bytes);
            load.Should().Throw<ArgumentException>().WithMessage("A program goes in RAM, $4000-$43FF; *");
        }
    }

    /// <summary>
    ///  The Desktop has the machine, with a screen of 24 rows and no sound, and types its pound sign.
    /// </summary>
    [TestMethod]
    public void TheDesktopRunsIt()
    {
        string folder = RomFolder();
        try
        {
            using MachineHost host = new(new() { ["machine"] = "zx81", ["romDirectory"] = folder });
            host.ScreenText().Split('\n').Should().HaveCount(24);
            host.HasSoundOption.Should().BeFalse();
            using Zx81DebugTarget target = LaunchWith([]);
            TypedText.Codes(target, "A\u00A3", out int skipped).Should().Equal('A', Zx81DebugTarget.Pound);
            skipped.Should().Be(0);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  On each model's own ROM, BASIC's start shows, a program that a launch loads runs from what BASIC leaves it, and
    ///  the ZX81's picture stays while it does. One that ends returns to BASIC, whenever in a picture it was loaded.
    ///  What is typed shows on the screen, the inverted cursor too.
    /// </summary>
    /// <param name="model">The launch's model.</param>
    /// <param name="rom">The model whose ROM it has.</param>
    [TestMethod]
    [DataRow("zx81", "zx81")]
    [DataRow("zx80", "zx80")]
    [DataRow("zx80", "zx81")]
    [DataRow("ts1000", "ts1000")]
    [DataRow("ts1500", "ts1500")]
    public void ProgramsRunOnTheRom(string model, string rom)
    {
        const string Cursor = "K";
        Zx81Model kind = Enum.Parse<Zx81Model>(model, ignoreCase: true);
        Zx81Roms roms = Zx81MameTraces.LoadRomsOrBuild(Enum.Parse<Zx81Model>(rom, ignoreCase: true));
        using Zx81DebugTarget target = new(new(kind, roms, 16));
        target.Boot(5);
        Text(target).Should().EndWith(Cursor);

        // LD HL,$7000, then INC (HL) and JR back to it.
        target.Load(0x6000, [0x21, 0x00, 0x70, 0x34, 0x18, 0xFD]);
        target.LeaveBasic();
        target.ProgramCounter = 0x6000;
        target.Boot(0.5);
        target.Peek(0x7000).Should().NotBe(target.Peek(0x7001), "the program runs");
        if (kind != Zx81Model.Zx80) { Text(target).Should().EndWith(Cursor, "the NMIs go on making the picture"); }

        // LD A,$2A, LD ($7000),A, RET.
        foreach (double seconds in (ReadOnlySpan<double>)[5, 5.004, 5.008, 5.012, 5.016])
        {
            using Zx81DebugTarget returns = new(new(kind, roms, 16));
            returns.Boot(seconds);
            returns.Load(0x6000, [0x3E, 0x2A, 0x32, 0x00, 0x70, 0xC9]);
            returns.LeaveBasic();
            returns.ProgramCounter = 0x6000;
            returns.Boot(1);
            returns.Peek(0x7000).Should().Be(0x2A, "the program ran");
            foreach (int code in TypedText.Codes(returns, "1 REM 5", out _)) { returns.Key(code).Should().BeTrue(); }
            returns.Boot(4);
            Text(returns).Should().EndWith("5L", "BASIC takes a line again after the program from {0} s", seconds);
        }

        using Zx81DebugTarget typed = new(new(kind, roms, 16));
        typed.Boot(5);
        foreach (int code in TypedText.Codes(typed, "1 REM 5\u00A3", out _)) { typed.Key(code).Should().BeTrue(); }
        typed.Boot(4);
        Text(typed).Should().Contain("5\u00A3").And.EndWith("L");
    }

    /// <summary>
    ///  Launches the machine on a ROM that loops.
    /// </summary>
    /// <param name="args">The launch's arguments, to which the ROM's folder is added.</param>
    /// <returns>The target.</returns>
    internal static Zx81DebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return Zx81DebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Makes a folder with each model's ROM, which loops, in its set's folder.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-zx81-").FullName;
        foreach ((string set, string file, int size) in s_roms)
        {
            File.WriteAllBytes(Path.Join(Directory.CreateDirectory(Path.Join(folder, set)).FullName, file), Rom(size));
        }

        return folder;
    }

    // DI, then JR to itself.
    private static byte[] Rom(int size) => [0xF3, 0x18, 0xFE, .. new byte[size - 3]];

    /// <summary>
    ///  Reads the screen's text, without the spaces at the ends of its lines.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The lines.</returns>
    internal static string Text(Zx81DebugTarget target) =>
        string.Join('\n', target.ReadTextSurface("visibleText")?.Rows.Select(row => row.TrimEnd()) ?? []).TrimEnd();
}
