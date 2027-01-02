// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68000;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A Macintosh that starts from a disk whose program loops, and then makes the disk driver's calls it is given.
/// </summary>
internal sealed class MacDiskComputer
{
    /// <summary>
    ///  Where <see cref="Call"/> has blocks read to and written from.
    /// </summary>
    internal const int Buffer = 0x1_0000;

    /// <summary>
    ///  The bytes in a block.
    /// </summary>
    internal const int BlockSize = 512;

    /// <summary>
    ///  The bytes of a sector's tags.
    /// </summary>
    internal const int TagSize = DiskCopyImage.TagSize;

    /// <summary>
    ///  The position mode of a call for blocks from the disk's start.
    /// </summary>
    internal const int FromStart = 1;

    /// <summary>
    ///  Of the driver's variables in low memory, the sector's number. Its tags or its MFM fields follow.
    /// </summary>
    internal const int DiskSector = 0x02FA;

    private const int RequestAddress = 0x1_8000;
    private const int ControlTrap = 0xA004;
    private const int FormatCode = 6;
    private readonly MediaSpeedPolicy _policy;

    /// <summary>
    ///  Initializes a new instance of the <see cref="MacDiskComputer"/> class.
    /// </summary>
    /// <param name="id">The machine, as projects name it, or <c>fdhd</c> or <c>classic</c>.</param>
    /// <param name="disk">The disk in the internal drive.</param>
    /// <param name="speed">The disk speed.</param>
    internal MacDiskComputer(string id, IMedium disk, MediaSpeed speed)
    {
        MacModel model = id switch
        {
            "mac128k" => MacModel.Mac128K,
            "mac512k" => MacModel.Mac512K,
            "mac512ke" => MacModel.Mac512KEnhanced,
            "macplus" => MacModel.MacPlus,
            "macse" => MacModel.MacSE,
            "fdhd" => MacModel.MacSEFdhd,
            _ => MacModel.MacClassic
        };

        Machine = MacRoms.LoadMachine(model);
        MacFloppyDrive drive = Machine.Bus.Drives.Internal;
        switch (disk)
        {
            case RecordedDisk35 recorded: drive.Insert(recorded); break;
            case Disk35Disk { IsMfm: true } blocks: drive.Insert(blocks); break;
            case Disk35Disk blocks:
                drive.Insert(DiskCopyImage.Create("", blocks.ToImage(), Labels(blocks), DiskCopyImage.MacintoshFormat(blocks.Sides)));
                break;
        }

        Target = new(Machine);
        _policy = new(Target);
        Speed = speed;
    }

    /// <summary>
    ///  Gets the machine.
    /// </summary>
    internal MacintoshMachine Machine { get; }

    /// <summary>
    ///  Gets the machine as a debugger sees it.
    /// </summary>
    internal MacDebugTarget Target { get; }

    /// <summary>
    ///  Gets how often a skip was reported.
    /// </summary>
    internal int Skips { get; private set; }

    /// <summary>
    ///  Gets or sets the disk speed.
    /// </summary>
    internal MediaSpeed Speed
    {
        get;
        set
        {
            field = value;
            _policy.Apply((Tape: null, Disk: value));
        }
    }

    /// <summary>
    ///  Gets the last call's result: 0, or an error.
    /// </summary>
    internal int Result => (short)Machine.Processor.Registers.D0;

    /// <summary>
    ///  Runs until the disk's program loops.
    /// </summary>
    internal void Start() => Until(() => Machine.Peek(Program) == 0x60 && Machine.Peek(Program + 1) == 0xFE);

    /// <summary>
    ///  Calls the disk's driver.
    /// </summary>
    /// <param name="trap">The trap: <c>_Read</c> or <c>_Write</c>.</param>
    /// <param name="first">The first block.</param>
    /// <param name="blocks">How many blocks.</param>
    /// <param name="mode">The position mode.</param>
    /// <returns>The clocks it took.</returns>
    internal ulong Call(int trap, int first, int blocks, int mode = FromStart) => Request(trap, block =>
    {
        BinaryPrimitives.WriteUInt32BigEndian(block[32..], Buffer);
        BinaryPrimitives.WriteUInt32BigEndian(block[36..], (uint)(blocks * BlockSize));
        BinaryPrimitives.WriteUInt16BigEndian(block[44..], (ushort)mode);
        BinaryPrimitives.WriteUInt32BigEndian(block[46..], (uint)(first * BlockSize));
    });

    /// <summary>
    ///  Formats the disk.
    /// </summary>
    internal void Format() => Request(ControlTrap, block =>
    {
        // The code, and for an 800K disk two sides.
        BinaryPrimitives.WriteUInt16BigEndian(block[26..], FormatCode);
        BinaryPrimitives.WriteUInt16BigEndian(block[28..], 0);
    });

    private ulong Request(int trap, Action<Span<byte>> fill)
    {
        Span<byte> request = Machine.Bus.Ram.Slice(RequestAddress, 0x100);
        request.Clear();
        BinaryPrimitives.WriteUInt16BigEndian(request, (ushort)trap);
        request[2] = 0x60;
        request[3] = 0xFE;
        Span<byte> block = request[0x80..];
        BinaryPrimitives.WriteUInt16BigEndian(block[22..], 1);
        BinaryPrimitives.WriteInt16BigEndian(block[24..], -5);
        fill(block);
        while (!Target.IsInstructionBoundary)
        {
            Target.RunCycles(1);
        }

        M68000Registers registers = Machine.Processor.Registers;
        registers.A0 = RequestAddress + 0x80;
        registers.ProgramCounter = RequestAddress;
        Machine.Processor.Registers = registers;
        ulong start = Target.MachineTicks;
        Until(() => Program == RequestAddress + 2);
        return Target.MachineTicks - start;
    }

    /// <summary>
    ///  Gets what is in the call's buffer.
    /// </summary>
    /// <param name="blocks">How many blocks of it.</param>
    /// <returns>The bytes.</returns>
    internal byte[] Data(int blocks) => Machine.Bus.Ram.Slice(Buffer, blocks * BlockSize).ToArray();

    /// <summary>
    ///  Gets what the driver keeps of the last sector.
    /// </summary>
    /// <returns>Its number, and its tags or its MFM fields.</returns>
    internal byte[] Driver() => Machine.Bus.Ram.Slice(DiskSector, 2 + TagSize).ToArray();

    private uint Program => Target.ProgramCounter;

    private static byte[] Labels(Disk35Disk disk) =>
        [.. Enumerable.Range(0, disk.ToImage().Length / BlockSize * TagSize).Select(at => (byte)((at * 5) + (at >> 8)))];

    private void Until(Func<bool> done)
    {
        for (int batch = 0; !done(); batch++)
        {
            batch.Should().BeLessThan(80_000, "the machine should be there by now");
            if (_policy.RunCycles(7993) is { } drive)
            {
                Skips++;
                drive.Should().BeSameAs(Machine.Bus.Drives.Internal);
            }

            if (Speed == MediaSpeed.Skip)
            {
                _policy.FallBack(tape: false).Should().BeNull("the drive is at work on a read that skips");
            }
        }
    }
}
