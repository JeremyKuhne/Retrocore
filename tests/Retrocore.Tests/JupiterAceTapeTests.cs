// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Machines.JupiterAce;
using Retrocore.Media;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Jupiter Ace's tapes, and its ROM's <c>SAVE</c>, <c>BSAVE</c>, <c>LOAD</c> and <c>BLOAD</c> with them.
/// </summary>
[TestClass]
public class JupiterAceTapeTests
{
    /// <summary>
    ///  A <c>.tap</c> image, whose blocks have no kind byte, gives the same image back, and its files' names.
    /// </summary>
    [TestMethod]
    public void ImagesComeBack()
    {
        byte[] image = Tape("game", isDictionary: true);
        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.LoadAce(image);
        codec.Format.Should().Be(SpectrumTapeCodec.AceTap);
        tape.IsDirty.Should().BeFalse();
        EncodedImage encoded = codec.Encode(tape.Snapshot());
        encoded.Bytes.Should().Equal(image);
        encoded.Losses.Should().BeEmpty();

        // The ROM writes 0 before a header and $FF before the data.
        tape.Blocks.Should().HaveCount(2);
        SpectrumTape.StandardData(tape.Blocks[0].Span)[0].Should().Be(0);
        SpectrumTape.StandardData(tape.Blocks[1].Span)[0].Should().Be(0xFF);
        JupiterAceTape.Files(tape).Should().Equal(("game", true));
        JupiterAceTape.Files(tape.ToTzx()).Should().Equal(("game", true));
        JupiterAceTape.Files(Tape("bytes", isDictionary: false)).Should().Equal(("bytes", false));
        JupiterAceTape.Files([1, 2, 3]).Should().BeEmpty();
        JupiterAceTape.Files([0xFF, 0xFF, .. new byte[ushort.MaxValue]]).Should().BeEmpty("its block has no room for a kind");
    }

    /// <summary>
    ///  What <c>SAVE</c> and <c>BSAVE</c> write is on the tape, and that tape, as a TZX image and as a TAP image, loads
    ///  again with <c>LOAD</c> and <c>BLOAD</c>. The recorder starts and stops itself.
    /// </summary>
    [TestMethod]
    public void WhatSaveWritesLoads()
    {
        JupiterAceRoms roms = JupiterAceMameTraces.LoadRomsOrBuild();
        using JupiterAceDebugTarget saver = new(new(roms, 16));
        JupiterAceCassetteDrive drive = saver.Machine.Bus.CassetteDrive;
        SpectrumTape tape = new();
        drive.Record(tape, "saved");
        saver.Boot(1);
        JupiterAceDebugTargetTests.Type(saver, ": seven 7 . ;\n");
        JupiterAceDebugTargetTests.Type(saver, "SAVE words\n");
        RunTape(saver, drive);
        JupiterAceDebugTargetTests.Type(saver, "0 100 BSAVE rom\n");
        RunTape(saver, drive);
        tape.IsDirty.Should().BeTrue();
        JupiterAceTape.Files(tape).Should().Equal(("words", true), ("rom", false));

        SpectrumTapeCodec codec = JupiterAceDebugTarget.TapeCodec(".tap");
        EncodedImage file = codec.Encode(tape.Snapshot());
        file.Losses.Should().BeEmpty();
        SpectrumTape[] copies = [SpectrumTape.FromTzx(tape.ToTzx()), SpectrumTapeCodec.LoadAce(file.Bytes).Tape];
        foreach (SpectrumTape copy in copies)
        {
            using JupiterAceDebugTarget loader = new(new(roms, 16));
            JupiterAceCassetteDrive player = loader.Machine.Bus.CassetteDrive;
            player.Play(copy, "saved");
            loader.Boot(1);
            loader.Accelerated.Should().BeFalse("FORTH reads the keyboard, not the tape");

            // The second line waits while the first one's tape moves, as its spaces would stop it.
            JupiterAceDebugTargetTests.Type(loader, "LOAD words\n24576 0 BLOAD rom\n");
            RunTape(loader, player);
            JupiterAceDebugTargetTests.Type(loader, "CLS seven\n");
            JupiterAceDebugTargetTests.Text(loader).Should().Contain("7");
            for (int i = 0; i < 100; i++) { loader.Peek((uint)(0x6000 + i)).Should().Be(roms.Rom.Span[i]); }
        }
    }

    /// <summary>
    ///  The Desktop types a tape's command, by its first file, and the ROM's <c>LOAD</c> starts the tape. The tape
    ///  speed setting says whether the machine runs as fast as it can then.
    /// </summary>
    /// <param name="isDictionary">Whether the file is words, not bytes.</param>
    /// <param name="command">The command.</param>
    [TestMethod]
    [DataRow(true, "LOAD game")]
    [DataRow(false, "0 0 BLOAD game")]
    public void TheDesktopTypesATapesCommand(bool isDictionary, string command)
    {
        JupiterAceRoms roms = JupiterAceMameTraces.LoadRomsOrBuild();
        string path = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(path, Tape("game", isDictionary));
            using JupiterAceDebugTarget target = new(new(roms, 16));
            JupiterAceCassetteDrive drive = target.Machine.Bus.CassetteDrive;
            drive.Play(SpectrumTapeCodec.LoadAce(File.ReadAllBytes(path)).Tape, path);
            CatalogMachine machine = MachineCatalog.Machines.Single(listed => listed.Id == "jupiterace");
            LoadScript script = LoadScript.For(machine, StartKind.Tape, path) ?? throw new AssertFailedException("No script.");
            script.Command.Should().Be(command);
            StartupRun typing = new(script);
            for (int tenth = 0; tenth < 200 && !drive.Transport.Motor; tenth++)
            {
                if (typing.Next(JupiterAceDebugTargetTests.Text(target)) is { } typed)
                {
                    foreach (char character in typed) { target.Key(character).Should().BeTrue(); }
                }

                target.Boot(0.1);
            }

            typing.Done.Should().BeTrue();
            drive.Transport.Motor.Should().BeTrue("the ROM listens");
            JupiterAceDebugTargetTests.Text(target).Should().Contain(command, "all of it was typed once FORTH took keys");
            MediaSpeedPolicy policy = new(target);
            target.Accelerated.Should().BeTrue();
            policy.Set(tape: true, MediaSpeed.Normal);
            target.Accelerated.Should().BeFalse();
            policy.Set(tape: true, MediaSpeed.Fast);
            target.Accelerated.Should().BeTrue();
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  The recorder takes a tape, records to a new file and gives the tape back.
    /// </summary>
    [TestMethod]
    public void TheRecorderIsADevice()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-ace-").FullName;
        try
        {
            string path = Path.Join(folder, "game.tap");
            File.WriteAllBytes(path, Tape("game", isDictionary: true));
            JsonObject args = new() { ["cassette"] = path, ["fastCassette"] = false };
            using JupiterAceDebugTarget target = JupiterAceDebugTargetTests.LaunchWith(args);
            JupiterAceCassetteDrive drive = target.Machine.Bus.CassetteDrive;
            drive.Media.Should().Be(new MediaState(path, SpectrumTapeCodec.AceTap, WriteProtected: true, Changed: false));
            target.FastCassette.Should().BeFalse();
            target.DeviceAction(drive, "eject", []);
            drive.Media.Should().BeNull();

            string recording = Path.Join(folder, "new.tap");
            target.DeviceAction(drive, "record", new() { ["path"] = recording });
            File.ReadAllBytes(recording).Should().BeEmpty();
            drive.Transport.Mode.Should().Be(TapeMode.Recording);
            string damaged = Path.Join(folder, "damaged.tap");
            File.WriteAllBytes(damaged, [26, 0, 1]);
            Action insert = () => target.DeviceAction(drive, "insert", new() { ["path"] = damaged });
            insert.Should().Throw<InvalidDataException>();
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
    ///  Makes a <c>.tap</c> image of a file with 100 bytes.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <param name="isDictionary">Whether it is words of the dictionary, not bytes of memory.</param>
    /// <returns>The image.</returns>
    internal static byte[] Tape(string name, bool isDictionary)
    {
        byte[] header = new byte[JupiterAceTape.HeaderSize];
        header[0] = isDictionary ? (byte)0 : (byte)1;
        for (int i = 0; i < 10; i++) { header[1 + i] = i < name.Length ? (byte)name[i] : (byte)' '; }
        header[11] = 100;
        (header[13], header[14]) = (0x51, 0x3C);
        byte[] data = [.. Enumerable.Range(0, 100).Select(value => (byte)(value * 7))];
        return [.. Block(header), .. Block(data)];

        static byte[] Block(byte[] bytes) =>
            [(byte)(bytes.Length + 1), 0, .. bytes, bytes.Aggregate((byte)0, (sum, value) => (byte)(sum ^ value))];
    }

    // Runs until the tape has moved and then stood for two seconds, as it does for less between a header and its data.
    private static void RunTape(JupiterAceDebugTarget target, JupiterAceCassetteDrive drive)
    {
        bool moved = false;
        for (int tenths = 0, idle = 0; tenths < 600 && !(moved && idle == 20); tenths++)
        {
            target.Boot(0.1);
            idle = drive.Transport.Motor ? 0 : idle + 1;
            moved |= drive.Transport.Motor;
        }

        moved.Should().BeTrue();
    }
}
