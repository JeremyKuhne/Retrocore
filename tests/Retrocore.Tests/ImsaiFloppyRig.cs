// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Imsai;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  An IMSAI 8080 with the FIF floppy system, its firmware built from the SDK's source, and a program that gives the FIF
///  commands as the manual says.
/// </summary>
internal sealed class ImsaiFloppyRig
{
    /// <summary>
    ///  Where the command string is.
    /// </summary>
    public const ushort String = 0x2000;

    /// <summary>
    ///  Where the sector's buffer is.
    /// </summary>
    public const ushort Buffer = 0x9000;

    // The pointer the command string has by default: 2 points to $2000.
    private const byte Pointer = 2;

    // The program's address, the count of bytes it is to send, and the bytes.
    private const ushort Program = 0x0100;
    private const ushort Count = 0x0200;
    private const ushort Values = 0x0201;

    // More CPU cycles than any command takes, retries included.
    private const ulong Patience = 20_000_000;

    private static readonly Lazy<byte[]> s_firmware =
        new(() => ImsaiSdkModules.AssembleFirmware().Sections[0].Bytes.ToArray());

    /// <summary>
    ///  Starts a machine without a disk, and with its FIF scanning for one.
    /// </summary>
    public ImsaiFloppyRig()
    {
        Machine = new(new ImsaiConfiguration { FloppyFirmware = Firmware });
        Machine.Reset();
        Machine.Run(100_000);

        // Waits for a count, sends that many bytes, and clears it.
        Store(0, [0xC3, Program & 0xFF, Program >> 8]);
        Store(
            Program,
            [
                0x3A, 0x00, 0x02,       // LDA Count
                0xB7,                   // ORA A
                0xCA, 0x00, 0x01,       // JZ Program
                0x47,                   // MOV B,A
                0x21, 0x01, 0x02,       // LXI H,Values
                0x7E,                   // MOV A,M
                0xD3, 0xFD,             // OUT $FD
                0x23,                   // INX H
                0x05,                   // DCR B
                0xC2, 0x0B, 0x01,       // JNZ, to the MOV A,M
                0x78,                   // MOV A,B
                0x32, 0x00, 0x02,       // STA Count
                0xC3, 0x00, 0x01        // JMP Program
            ]);

        Machine.FrontPanel.Run();
    }

    /// <summary>
    ///  Gets the firmware.
    /// </summary>
    public static byte[] Firmware => s_firmware.Value;

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    public ImsaiMachine Machine { get; }

    /// <summary>
    ///  Gets the FIF.
    /// </summary>
    public ImsaiFloppyController Floppy =>
        Machine.Bus.Floppy ?? throw new InvalidOperationException("The machine has no FIF.");

    /// <summary>
    ///  Gets the command string's status.
    /// </summary>
    public byte Status => Machine.Bus.Peek(String + 1);

    /// <summary>
    ///  Makes a disk whose sectors' bytes say where they are.
    /// </summary>
    /// <returns>The disk.</returns>
    public static FloppyDisk NumberedDisk()
    {
        byte[] image = new byte[Ibm3740Format.Length];
        for (int index = 0; index < image.Length; index++) { image[index] = Numbered(index); }
        return Ibm3740Format.Read(image);
    }

    /// <summary>
    ///  Gets a sector of <see cref="NumberedDisk"/>.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="sector">The sector, from 1.</param>
    /// <returns>Its bytes.</returns>
    public static byte[] NumberedSector(int track, int sector)
    {
        int start = ((track * Ibm3740Format.SectorsPerTrack) + sector - 1) * Ibm3740Format.SectorSize;
        return [.. Enumerable.Range(start, Ibm3740Format.SectorSize).Select(Numbered)];
    }

    /// <summary>
    ///  Puts a disk in a drive.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="drive">The drive.</param>
    public void Insert(FloppyDisk disk, int drive = 0) => Floppy.Interface.Drives[drive].Insert(disk, "test", "3740");

    /// <summary>
    ///  Runs a command string, and returns when the firmware puts a status in it.
    /// </summary>
    /// <param name="command">The string, with its status.</param>
    /// <returns>The status.</returns>
    public byte Run(ReadOnlySpan<byte> command)
    {
        Store(String, command);
        Send([Pointer]);
        ulong end = Machine.Processor.CycleCount + Patience;
        byte before = command[1];
        while (Status == before && Machine.Processor.CycleCount < end) { Machine.Run(1_000); }
        Status.Should().NotBe(before, "the command should end");

        // The firmware stores the status before it is done with the board.
        Machine.Run(1_000);
        return Status;
    }

    /// <summary>
    ///  Runs a command string for a sector of drive 0, with <see cref="Buffer"/>.
    /// </summary>
    /// <param name="command">The command, in the high 4 bits.</param>
    /// <param name="track">The track.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>The status.</returns>
    public byte RunSector(byte command, byte track, byte sector) =>
        Run([(byte)(command | 1), 0, 0, track, sector, Buffer & 0xFF, Buffer >> 8]);

    /// <summary>
    ///  Has the program send bytes to the FIF's port, and waits until the FIF has let it send them all.
    /// </summary>
    /// <param name="values">The bytes.</param>
    /// <returns>The CPU cycles that took.</returns>
    public ulong Send(ReadOnlySpan<byte> values)
    {
        Store(Values, values);
        Store(Count, [(byte)values.Length]);
        ulong start = Machine.Processor.CycleCount;
        while (Machine.Bus.Peek(Count) != 0 && Machine.Processor.CycleCount < start + Patience) { Machine.Run(20); }
        Machine.Bus.Peek(Count).Should().Be(0, "the FIF should take the bytes");
        return Machine.Processor.CycleCount - start;
    }

    /// <summary>
    ///  Puts bytes in the computer's memory.
    /// </summary>
    /// <param name="address">Where.</param>
    /// <param name="bytes">The bytes.</param>
    public void Store(ushort address, ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes) { Machine.Bus.Write(address++, value); }
    }

    /// <summary>
    ///  Gets bytes of the computer's memory.
    /// </summary>
    /// <param name="address">Where.</param>
    /// <param name="count">How many.</param>
    /// <returns>The bytes.</returns>
    public byte[] Load(ushort address, int count) =>
        [.. Enumerable.Range(address, count).Select(at => Machine.Bus.Peek((ushort)at))];

    private static byte Numbered(int index) =>
        (byte)((index / Ibm3740Format.SectorSize * 37) + (index % Ibm3740Format.SectorSize));
}
