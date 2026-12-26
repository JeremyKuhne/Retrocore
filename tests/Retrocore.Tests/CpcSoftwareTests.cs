// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using Retrocore.Machines.Cpc;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The CPC's own software: BASIC, AMSDOS, and CP/M 2.2 and CP/M Plus from their disks.
/// </summary>
[TestClass]
public class CpcSoftwareTests
{
    /// <summary>
    ///  BASIC starts, takes a typed line and answers it.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="version">BASIC's version.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464, "BASIC 1.0")]
    [DataRow(CpcModel.Cpc664, "BASIC 1.1")]
    [DataRow(CpcModel.Cpc6128, "BASIC 1.1")]
    public void BasicAnswers(CpcModel model, string version)
    {
        CpcMachine machine = Start(model);
        Screen(machine).Should().ContainInOrder(" " + version, "Ready");
        Type(machine, "print 6*7;\"[\\]\r", seconds: 1);
        Screen(machine).Should().ContainInOrder("Ready", "print 6*7;\"[\\]", " 42 [\\]", "Ready");
    }

    /// <summary>
    ///  AMSDOS saves a program on a blank formatted disk, lists it and runs it after a reset.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc664)]
    [DataRow(CpcModel.Cpc6128)]
    public void DiskSavesAndRuns(CpcModel model)
    {
        CpcMachine machine = Start(model);
        machine.Bus.Drives[0].Insert(CpcDskFormat.Read(BlankImage()), "blank", CpcDskFormat.Name);
        Type(machine, "10 print \"from disk\"\rsave \"hello\"\r", seconds: 5);
        Type(machine, "cls:cat\r", seconds: 3);
        Screen(machine).Should().ContainInOrder("Drive A: user  0", "HELLO   .BAS   1K", "177K free");

        machine.Reset();
        machine.Run(3 * Second);
        Type(machine, "run \"hello\"\r", seconds: 4);
        Screen(machine).Should().ContainInOrder("run \"hello\"", "from disk", "Ready");
    }

    /// <summary>
    ///  CP/M 2.2 starts from its disk on a 664, and CP/M Plus, which needs the second 64K, on a 6128.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="disk">The disk in MAME's list.</param>
    /// <param name="banner">What it says first.</param>
    /// <param name="file">A file that <c>DIR</c> lists.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc664, "cpm22uk1", "CP/M 2.2", "PIP")]
    [DataRow(CpcModel.Cpc6128, "cpmplusd", "CP/M Plus", "PIP")]
    public void CpmStarts(CpcModel model, string disk, string banner, string file)
    {
        CpcMachine machine = Start(model);
        machine.Bus.Drives[0].Insert(CpcDskFormat.Read(LoadDiskOrSkip(disk)), disk, CpcDskFormat.Name);
        Type(machine, "|cpm\r", seconds: 12);
        Type(machine, "dir\r", seconds: 3);
        string screen = string.Join('\n', Screen(machine));
        screen.Should().Contain(banner).And.Contain("A>dir").And.Contain(file);
    }

    private const ulong Second = CpcBus.ClockHertz;

    /// <summary>
    ///  Makes a machine that has started BASIC, or ends the test inconclusive without its ROMs.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The machine.</returns>
    internal static CpcMachine Start(CpcModel model)
    {
        CpcMachine machine = new(model, CpcMameTraces.LoadRomsOrSkip(model));
        machine.Run(3 * Second);
        return machine;
    }

    /// <summary>
    ///  Types, and runs the machine after the last key.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">What to type.</param>
    /// <param name="seconds">How long to run it for.</param>
    internal static void Type(CpcMachine machine, string text, int seconds)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.StepCycle(); }
        machine.Run((ulong)seconds * Second);
    }

    /// <summary>
    ///  Reads the screen's 25 lines by the shapes of the firmware's characters, which are 8 by 8 pixels in every mode,
    ///  from the address the 6845 has. What it doesn't know is a question mark.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The lines, without the spaces at their ends.</returns>
    internal static string[] Screen(CpcMachine machine)
    {
        const int Shapes = 0x3800;
        CpcVideo video = machine.Bus.Video;
        CpcRoms roms = CpcMameTraces.LoadRomsOrSkip(machine.Model);
        Dictionary<ulong, char> characters = [];
        for (int code = ' '; code < 0x7F; code++)
        {
            characters[BinaryPrimitives.ReadUInt64BigEndian(roms.Firmware.Span[(Shapes + (code * 8))..])] = (char)code;
        }

        int start = (video.Crtc[12] << 8) | video.Crtc[13];
        int bytes = video.Mode == 2 ? 1 : 2;
        string[] screen = new string[25];
        for (int row = 0; row < screen.Length; row++)
        {
            char[] text = new char[80 / bytes];
            for (int column = 0; column < text.Length; column++) { text[column] = Character(row, column * bytes); }
            screen[row] = new string(text).TrimEnd();
        }

        return screen;

        char Character(int row, int column)
        {
            ulong shape = 0;
            for (int line = 0; line < 8; line++)
            {
                int address = CpcVideo.ScreenAddress(start + (((row * 80) + column) / 2), line) | (column & 1);
                int dots = machine.Bus.Ram[address];

                // In mode 1 a pixel's two bits are four apart, and either makes it another pen than the paper's.
                if (bytes == 2) { dots = (Pens(dots) << 4) | Pens(machine.Bus.Ram[address + 1]); }
                shape = (shape << 8) | (byte)dots;
            }

            return characters.GetValueOrDefault(shape, '?');
        }

        static int Pens(int value) => (value >> 4) | (value & 0x0F);
    }

    /// <summary>
    ///  Makes a blank disk in AMSDOS's data format: 40 tracks of nine 512-byte sectors, numbered from $C1 (SOFT 158A).
    /// </summary>
    /// <returns>The <c>.dsk</c> file.</returns>
    internal static byte[] BlankImage()
    {
        const int Tracks = 40;
        const int Sectors = 9;
        const int TrackSize = 0x100 + (Sectors * 512);
        byte[] image = new byte[0x100 + (Tracks * TrackSize)];
        image.AsSpan().Fill(0xE5);
        Span<byte> header = image.AsSpan(0, 0x100);
        header.Clear();
        "MV - CPCEMU Disk-File\r\nDisk-Info\r\n"u8.CopyTo(header);
        header[0x30] = Tracks;
        header[0x31] = 1;
        BinaryPrimitives.WriteUInt16LittleEndian(header[0x32..], TrackSize);
        for (int track = 0; track < Tracks; track++)
        {
            Span<byte> information = image.AsSpan(0x100 + (track * TrackSize), 0x100);
            information.Clear();
            "Track-Info\r\n"u8.CopyTo(information);
            information[0x10] = (byte)track;
            information[0x14] = 2;
            information[0x15] = Sectors;
            information[0x16] = 0x52;
            information[0x17] = 0xE5;
            for (int sector = 0; sector < Sectors; sector++)
            {
                Span<byte> entry = information[(0x18 + (sector * 8))..];
                entry[0] = (byte)track;
                entry[2] = (byte)(0xC1 + sector);
                entry[3] = 2;
            }
        }

        return image;
    }

    private static byte[] LoadDiskOrSkip(string name)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_CPC_MEDIA");
        string path = Path.Join(directory, "cpc_flop", "cpc_flop", name + ".zip");
        if (directory is null || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_CPC_MEDIA to a folder with MAME's cpc_flop list.");
        }

        using ZipArchive archive = ZipFile.OpenRead(path);
        using Stream stream = archive.Entries[0].Open();
        using MemoryStream bytes = new();
        stream.CopyTo(bytes);
        return bytes.ToArray();
    }
}
