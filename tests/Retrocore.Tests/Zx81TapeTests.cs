// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Zx81;
using Retrocore.Media;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The ZX80's and ZX81's tapes and programs' files, and the ROMs' <c>SAVE</c> and <c>LOAD</c> with them.
/// </summary>
[TestClass]
public class Zx81TapeTests
{
    /// <summary>
    ///  A program's file is a tape with a block that gives the same file back.
    /// </summary>
    /// <param name="format">The file's format.</param>
    [TestMethod]
    [DataRow("P")]
    [DataRow("P81")]
    [DataRow("O")]
    public void FilesComeBack(string format)
    {
        byte[] file = Program(format);
        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.LoadZx81([.. file, 1, 2], $"my game.{format}");
        codec.Format.Should().Be(format);
        tape.IsDirty.Should().BeFalse();
        EncodedImage image = codec.Encode(tape.Snapshot());
        image.Bytes.Should().Equal(file, "without what is after the program");
        image.Losses.Should().BeEmpty();

        ReadOnlySpan<byte> data = Zx81Tape.BlockData(tape.Blocks[0].Span);
        ReadOnlySpan<byte> name = format switch
        {
            "P" => [0x32, 0x3E, 0x00, 0x2C, 0x26, 0x32, 0xAA], // MY GAME
            "P81" => [0x26, 0xA7], // AB
            _ => []
        };

        data[..name.Length].SequenceEqual(name).Should().BeTrue();
        SpectrumTape.FromTzx(tape.ToTzx()).Blocks[0].Span.SequenceEqual(tape.Blocks[0].Span).Should().BeTrue();
    }

    /// <summary>
    ///  An empty file is a blank tape, and a tape with none or several programs says what a file leaves out.
    /// </summary>
    [TestMethod]
    public void FilesHoldOneProgram()
    {
        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.LoadZx81([], "blank.p");
        codec.Encode(tape.Snapshot()).Bytes.Should().BeEmpty();
        byte[] file = Program("P");
        Zx81Tape.Append(tape, [.. Zx81Tape.NameCodes("one"), .. file]);
        Zx81Tape.Append(tape, [.. Zx81Tape.NameCodes("two"), .. file]);
        tape.Append([0, 1, 2]);
        EncodedImage image = codec.Encode(tape.Snapshot());
        image.Bytes.Should().Equal(file);
        image.Losses.Should().Equal("The programs after the first.", "1 block that a ZX81's SAVE doesn't make.");
    }

    /// <summary>
    ///  A file that isn't a program, or that ends before it says, is refused.
    /// </summary>
    [TestMethod]
    public void DamagedFilesAreRefused()
    {
        foreach (string format in (ReadOnlySpan<string>)["P", "P81", "O"])
        {
            byte[] file = Program(format);
            Action read = () => SpectrumTapeCodec.LoadZx81(file[..^1], $"a.{format}");
            read.Should().Throw<InvalidDataException>().WithMessage("*its end isn't where it says it is.");
        }

        Action other = () => SpectrumTapeCodec.LoadZx81([1, 2, 3], "a.tap");
        other.Should().Throw<InvalidDataException>().WithMessage("*.tzx, .p, .p81, .o or .wav file.");
    }

    /// <summary>
    ///  A name's characters are the machine's codes, and there is always one.
    /// </summary>
    [TestMethod]
    public void NamesHaveTheMachinesCodes()
    {
        Zx81Tape.NameCodes("a9.z").Should().Equal(0x26, 0x25, 0x1B, 0xBF);
        Zx81Tape.NameCodes("_x").Should().Equal(0x00, 0xBD);
        Zx81Tape.NameCodes("").Should().Equal(0x80);
        Zx81Tape.NameCodes(new('a', 100)).Should().HaveCount(32);
    }

    /// <summary>
    ///  What a ROM's <c>SAVE</c> writes is a program on the tape, and that tape, as a TZX image and as a program's file,
    ///  loads again with <c>LOAD</c>. The recorder starts and stops itself.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="format">The format of its programs' files.</param>
    [TestMethod]
    [DataRow("zx81", "P")]
    [DataRow("zx80", "O")]
    [DataRow("ts1500", "P81")]
    public void WhatSaveWritesLoads(string model, string format)
    {
        Zx81Model kind = Enum.Parse<Zx81Model>(model, ignoreCase: true);
        Zx81Roms roms = Zx81MameTraces.LoadRomsOrBuild(kind);
        bool isZx80 = kind == Zx81Model.Zx80;
        using Zx81DebugTarget saver = new(new(kind, roms, 16));
        Zx81CassetteDrive drive = saver.Machine.Bus.CassetteDrive;
        SpectrumTape tape = new();
        drive.Record(tape, "saved");
        saver.Boot(5);
        Enter(saver, isZx80 ? "7YSAVED\n" : "7ESAVED\n"); // REM
        Enter(saver, isZx80 ? "E\n" : "S\"TEST\"\n");
        RunTape(saver, drive);
        tape.Blocks.Should().HaveCount(1);
        tape.IsDirty.Should().BeTrue();

        ReadOnlySpan<byte> data = Zx81Tape.BlockData(tape.Blocks[0].Span);
        if (!isZx80) { data[..4].SequenceEqual(Zx81Tape.NameCodes("TEST")).Should().BeTrue(); }
        EncodedImage file = SpectrumTapeCodec.For(format).Encode(tape.Snapshot());
        file.Losses.Should().BeEmpty();
        file.Bytes.Should().NotBeEmpty();

        Zx81Tape.MachineOf(tape.ToTzx()).Should().Be(isZx80 ? "zx80" : "zx81");
        SpectrumTape[] copies =
        [
            SpectrumTape.FromTzx(tape.ToTzx()),
            SpectrumTapeCodec.LoadZx81(file.Bytes, $"test.{format}").Tape
        ];

        foreach (SpectrumTape copy in copies)
        {
            using Zx81DebugTarget loader = new(new(kind, roms, 16));
            Zx81CassetteDrive player = loader.Machine.Bus.CassetteDrive;
            player.Play(copy, "saved");
            loader.Boot(5);
            loader.Accelerated.Should().BeFalse("BASIC reads the keyboard, not the tape");
            Enter(loader, isZx80 ? "W\n" : "J\"\"\n");
            RunTape(loader, player);
            Enter(loader, "\n");
            loader.Boot(2);
            Zx81DebugTargetTests.Text(loader).Should().Contain("7").And.Contain("REM SAVED");
        }
    }

    /// <summary>
    ///  The Desktop types a tape's command once the cursor shows, and the ROM's <c>LOAD</c> starts the tape. The tape speed
    ///  setting says whether the machine runs as fast as it can then.
    /// </summary>
    /// <param name="model">The model, by its id in the list of machines.</param>
    [TestMethod]
    [DataRow("zx81")]
    [DataRow("zx80")]
    [DataRow("ts1500")]
    public void TheDesktopTypesATapesCommand(string model)
    {
        Zx81Model kind = Enum.Parse<Zx81Model>(model, ignoreCase: true);
        Zx81Roms roms = Zx81MameTraces.LoadRomsOrBuild(kind);
        using Zx81DebugTarget target = new(new(kind, roms, 16));
        Zx81CassetteDrive drive = target.Machine.Bus.CassetteDrive;
        SpectrumTape tape = new();
        byte[] program = Program(kind == Zx81Model.Zx80 ? "O" : "P81");
        Zx81Tape.Append(tape, program);
        drive.Play(tape, "game.tzx");
        CatalogMachine machine = MachineCatalog.Machines.Single(listed => listed.Id == model);
        StartupRun typing = new(LoadScript.For(machine, StartKind.Tape, "game.tzx") ?? throw new AssertFailedException("No script."));
        for (int tenth = 0; tenth < 200 && !drive.Transport.Motor; tenth++)
        {
            target.Boot(0.1);
            if (typing.Next(Zx81DebugTargetTests.Text(target)) is { } typed)
            {
                foreach (char character in typed) { target.Key(character).Should().BeTrue(); }
            }
        }

        typing.Done.Should().BeTrue();
        drive.Transport.Motor.Should().BeTrue("LOAD listens");
        MediaSpeedPolicy policy = new(target);
        target.Accelerated.Should().BeTrue();
        policy.Set(tape: true, MediaSpeed.Normal);
        target.Accelerated.Should().BeFalse();
        policy.Set(tape: true, MediaSpeed.Fast);
        target.Accelerated.Should().BeTrue();
    }

    /// <summary>
    ///  A program's file that a launch starts is in memory as <c>LOAD</c> leaves it: the ZX81's runs on from the line
    ///  after its <c>SAVE</c>, and the ZX80's waits for <c>RUN</c>.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="source">The model whose ROM it has.</param>
    [TestMethod]
    [DataRow("zx81", "zx81")]
    [DataRow("ts1000", "ts1000")]
    [DataRow("ts1500", "ts1500")]
    [DataRow("zx80", "zx80")]
    [DataRow("zx80", "zx81")]
    public void ProgramsStart(string model, string source)
    {
        Zx81Model kind = Enum.Parse<Zx81Model>(model, ignoreCase: true);
        Zx81Roms roms = Zx81MameTraces.LoadRomsOrBuild(Enum.Parse<Zx81Model>(source, ignoreCase: true));
        bool isZx80 = source == "zx80";
        using Zx81DebugTarget saver = new(new(kind, roms, 16));
        Zx81CassetteDrive drive = saver.Machine.Bus.CassetteDrive;
        SpectrumTape tape = new();
        drive.Record(tape, "saved");
        saver.Boot(5);
        if (!isZx80) { Enter(saver, "10S\"T\"\n"); }
        Enter(saver, isZx80 ? "20O\"RUNNING\"\n" : "20P\"RUNNING\"\n");
        Enter(saver, isZx80 ? "E\n" : "R\n");
        RunTape(saver, drive);

        string format = isZx80 ? "O" : "P";
        string folder = Directory.CreateTempSubdirectory("retrocore-zx81-").FullName;
        try
        {
            string path = Path.Join(folder, $"program.{format.ToLowerInvariant()}");
            File.WriteAllBytes(path, SpectrumTapeCodec.For(format).Encode(tape.Snapshot()).Bytes);
            string rom = Path.Join(folder, kind switch
            {
                Zx81Model.Zx80 => "zx80.rom",
                Zx81Model.Ts1000 => "zx81a.rom",
                Zx81Model.Ts1500 => "d2364c_649.u2",
                _ => "zx81b.rom"
            });

            File.WriteAllBytes(rom, roms.Rom.ToArray());
            JsonObject args = new() { ["model"] = model, ["romDirectory"] = folder, ["executable"] = path };
            using Zx81DebugTarget target = Zx81DebugTarget.Launch(args);
            target.Hardware().Single(row => row.Id == "program").Value.Should().Be(Path.GetFileName(path));
            if (isZx80) { Enter(target, "R\n"); }
            target.Boot(3);
            Zx81DebugTargetTests.Text(target).Should().StartWith("RUNNING");

            // BASIC goes on from there.
            Enter(target, "\n");
            Enter(target, isZx80 ? "O\"AGAIN\"\n" : "P\"AGAIN\"\n");
            target.Boot(3);
            Zx81DebugTargetTests.Text(target).Should().Contain("AGAIN");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch refuses a program that another ROM runs or that doesn't fit, and any other file.
    /// </summary>
    [TestMethod]
    public void OtherProgramsAreRefused()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-zx81-").FullName;
        try
        {
            Refused("a.o", Program("O"), "The program is a ZX80's*", []);
            Refused("a.p", Program("P"), "The program is a ZX81's*", new() { ["model"] = "zx80" });
            Refused("a.tap", [], "executable must be a .p, .p81 or .o file.", []);
            byte[] large = new byte[0x500];
            Program("P").CopyTo(large, 0);
            (large[0x0B], large[0x0C]) = (0x09, 0x45);
            Refused("large.p", large, "The program needs more than 1 KB*", new() { ["ramKilobytes"] = 1 });
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        void Refused(string name, byte[] file, string message, JsonObject args)
        {
            string path = Path.Join(folder, name);
            File.WriteAllBytes(path, file);
            args["executable"] = path;
            Action launch = () => Zx81DebugTargetTests.LaunchWith(args);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  The recorder takes a tape, records to a new file and gives the tape back.
    /// </summary>
    [TestMethod]
    public void TheRecorderIsADevice()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-zx81-").FullName;
        try
        {
            string path = Path.Join(folder, "game.p");
            File.WriteAllBytes(path, Program("P"));
            JsonObject args = new() { ["cassette"] = path, ["fastCassette"] = false };
            using Zx81DebugTarget target = Zx81DebugTargetTests.LaunchWith(args);
            Zx81CassetteDrive drive = target.Machine.Bus.CassetteDrive;
            drive.Media.Should().Be(new MediaState(path, "P", WriteProtected: true, Changed: false));
            target.FastCassette.Should().BeFalse();
            target.DeviceAction(drive, "eject", []);
            drive.Media.Should().BeNull();

            string recording = Path.Join(folder, "new.p");
            target.DeviceAction(drive, "record", new() { ["path"] = recording });
            File.ReadAllBytes(recording).Should().BeEmpty();
            drive.Transport.Mode.Should().Be(TapeMode.Recording);
            string foreign = Path.Join(folder, "game.o");
            Action other = () => target.DeviceAction(drive, "record", new() { ["path"] = foreign });
            other.Should().Throw<ArgumentException>().WithMessage("A .o file is a ZX80's program*");
            File.WriteAllBytes(foreign, Program("O"));
            Action insert = () => target.DeviceAction(drive, "insert", new() { ["path"] = foreign });
            insert.Should().Throw<ArgumentException>().WithMessage("A .o file is a ZX80's program*");
            drive.Media?.Label.Should().Be(recording);
            Action format = () => target.DeviceAction(drive, "format", []);
            format.Should().Throw<ArgumentException>();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Makes a program's file with 200 bytes of memory.
    /// </summary>
    /// <param name="format">The file's format, <c>P</c>, <c>P81</c>, whose name is AB, or <c>O</c>.</param>
    /// <returns>The file.</returns>
    internal static byte[] Program(string format)
    {
        bool isZx80 = format == "O";
        byte[] memory = new byte[200];
        for (int i = 0; i < memory.Length; i++) { memory[i] = (byte)(i * 7); }
        int end = (isZx80 ? 0x4000 : 0x4009) + memory.Length;
        int offset = isZx80 ? 0x0A : 0x0B;
        (memory[offset], memory[offset + 1]) = ((byte)end, (byte)(end >> 8));
        return format == "P81" ? [0x26, 0xA7, .. memory] : memory;
    }

    // Types a line, as a person would, a whole word where BASIC takes one from the key.
    private static void Enter(Zx81DebugTarget target, string line)
    {
        foreach (int code in TypedText.Codes(target, line, out _)) { target.Key(code).Should().BeTrue(); }
        for (int i = 0; i < 300 && target.Machine.Bus.Typing.Pending > 0; i++) { target.Boot(0.1); }
        target.Boot(0.5);
    }

    // Runs until the tape has moved and stopped, for a minute at most.
    private static void RunTape(Zx81DebugTarget target, Zx81CassetteDrive drive)
    {
        bool moved = false;
        for (int i = 0; i < 600; i++)
        {
            target.Boot(0.1);
            if (drive.Transport.Motor)
            {
                moved = true;
                target.Accelerated.Should().BeTrue();
            }
            else if (moved)
            {
                break;
            }
        }

        moved.Should().BeTrue();
        target.Boot(1);
    }
}
