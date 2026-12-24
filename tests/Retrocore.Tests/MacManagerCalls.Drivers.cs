// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;

namespace Retrocore.Tests;

// The drivers, the SCSI Manager and the Time Manager.
internal sealed partial class MacManagerCalls
{
    // The drivers that are always open: the sound's and the disks'.
    private const int SoundDriver = -4;
    private const int DiskDriver = -5;

    /// <summary>
    ///  Sets tasks of the Time Manager, which run when their time comes, and not after they are removed.
    /// </summary>
    public void UseTasks()
    {
        // The machine may just be in an interrupt's routine.
        while ((machine.Processor.Registers.StatusRegister & 0x700) != 0) { checker.Step(); }

        // Each adds 1 to its own word: ADDQ.W #1,counts, and RTS.
        uint counts = _calls.Words(0, 0, 0);
        uint[] tasks = new uint[3];
        for (int index = 0; index < tasks.Length; index++)
        {
            uint count = counts + 2 * (uint)index;
            uint routine = _calls.Words(0x5279, (int)(count >> 16), (int)count, 0x4E75);
            tasks[index] = _calls.Words(0, 0, 0, (int)(routine >> 16), (int)routine, 0, 0);
            System("InsTime", tasks[index]);
        }

        // The disks' driver has a task of its own, and while the timer runs for that, others come at a wrong time.
        uint manager = _calls.LongAt(TimeManager);
        for (int count = 0; count < 100 && _calls.LongAt(manager + 4) != 0; count++)
        {
            Wait(milliseconds: 100);
        }

        _calls.LongAt(manager + 4).Should().Be(0, "no task waits");
        System("PrimeTime", tasks[0], 20);
        System("PrimeTime", tasks[1], 5);
        System("PrimeTime", tasks[2], 200);
        Wait(milliseconds: 10);
        Counts().Should().Equal(0, 1, 0);
        Wait(milliseconds: 20);
        Counts().Should().Equal(1, 1, 0);

        // A removed task doesn't run any more.
        foreach (uint task in tasks) { System("RmvTime", task); }
        Wait(milliseconds: 250);
        Counts().Should().Equal(1, 1, 0);

        short[] Counts() => [_calls.At(counts), _calls.At(counts + 2), _calls.At(counts + 4)];
    }

    /// <summary>
    ///  Plays the sound driver's three kinds of sound.
    /// </summary>
    public void UseSound()
    {
        // The first word tells the kind: a square wave's three words are the timer's count, how loud and how long.
        uint tones = _calls.Words(-1, 1000, 200, 3, 2000, 100, 2, 0, 0, 0);
        uint clock = Ticks();
        Drive("Write", SoundDriver, buffer: tones, count: 20).Should().Be(0);
        (Ticks() - clock).Should().BeInRange(4, 9, "3 and 2 ticks");

        // A wave of any form: how fast to go through its bytes, and them.
        byte[] wave = new byte[6 + 740];
        wave[3] = 1;
        for (int index = 6; index < wave.Length; index++) { wave[index] = (byte)(index * 8); }
        Drive("Write", SoundDriver, buffer: _calls.Bytes(wave), count: wave.Length).Should().Be(0);

        // Four voices: how long, then each one's rate and place, and the addresses of the waves of 256 bytes.
        uint form = _calls.Bytes([.. Enumerable.Range(0, 256).Select(index => (byte)index)]);
        int[] rates = [1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0, 4, 0, 0, 0];
        int[] forms = [Hi(form), Lo(form), Hi(form), Lo(form), Hi(form), Lo(form), Hi(form), Lo(form)];
        uint voices = _calls.Words([6, .. rates, .. forms]);
        Drive("Write", SoundDriver, buffer: _calls.Words(1, Hi(voices), Lo(voices)), count: 6).Should().Be(0);

        // A sound that is stopped before its end.
        Drive("Write", SoundDriver, buffer: _calls.Words(-1, 1000, 200, 30000, 0, 0, 0), count: 14, isLater: true);
        Wait(milliseconds: 50);
        Drive("KillIO", SoundDriver).Should().Be(0);
        Call("SysBeep", 5);
    }

    /// <summary>
    ///  Sends and receives through both serial ports' drivers, and has them obey the control calls.
    /// </summary>
    public void UseSerialPorts()
    {
        foreach (bool isPrinter in (bool[])[false, true])
        {
            SccSerialPort port = isPrinter ? machine.Bus.PrinterPort : machine.Bus.ModemPort;
            (int input, int output) = isPrinter ? (-8, -9) : (-6, -7);
            Open(isPrinter ? ".BOut" : ".AOut").Should().Be((0, output));
            Open(isPrinter ? ".BIn" : ".AIn").Should().Be((0, input));

            // 9600 bits a second, 8 bits and a stop bit.
            Control(output, 8, 0x4C0A).Should().Be(0);
            Drive("Write", output, buffer: _calls.Bytes("HELLO"u8), count: 5).Should().Be(0);
            Wait(milliseconds: 10);
            port.Device.Held[^5..].ToArray().Should().Equal("HELLO"u8.ToArray());

            port.Sender.Send("abc"u8);
            Wait(milliseconds: 10);
            uint status = _calls.Words(0, 0, 0);
            Status(input, 2, status).Should().Be(0);
            _calls.LongAt(status).Should().Be(3, "three characters wait");
            uint buffer = _calls.Bytes(new byte[8]);
            Drive("Read", input, buffer: buffer, count: 3).Should().Be(0);
            _calls.BytesAt(buffer, 3).Should().Equal("abc"u8.ToArray());

            // A read that waits for its characters, and one that is forgotten.
            Drive("Read", input, buffer: buffer, count: 2, isLater: true);
            port.Sender.Send("de"u8);
            Wait(milliseconds: 20);
            _calls.At(_request + 16).Should().Be(0);
            Drive("Read", input, buffer: buffer, count: 2, isLater: true);
            Drive("KillIO", input).Should().Be(0);

            // XOn and XOff both ways: the other computer's XOff holds the output.
            Control(output, 10, 0x0100, 0x1113, 0, 0x0100).Should().Be(0);
            port.Sender.Send([0x13]);
            Wait(milliseconds: 10);
            int held = port.Device.Held.Length;
            Drive("Write", output, buffer: _calls.Bytes("xy"u8), count: 2, isLater: true);
            Wait(milliseconds: 20);
            port.Device.Held.Length.Should().BeLessThan(held + 2);
            port.Sender.Send([0x11]);
            Wait(milliseconds: 20);
            port.Device.Held[^2..].ToArray().Should().Equal("xy"u8.ToArray());

            Control(output, 11).Should().Be(0);
            Control(output, 12).Should().Be(0);
            Control(output, 13, 1200).Should().Be(_hasLargeRom ? 0 : -17);
            Control(output, 9, Hi(buffer), Lo(buffer), 8).Should().Be(0);
            Control(output, 9, 0, 0, 0).Should().Be(0);
            if (_hasLargeRom)
            {
                foreach (int code in (int[])[17, 18, 21, 22, 23, 24, 25, 26])
                {
                    Control(output, code, 0).Should().Be(0);
                }

                Control(output, 27).Should().Be(0);
            }

            Status(input, 8, status).Should().Be(0);
            Control(output, 15).Should().Be(-17, "there is no such call");
            Drive("Close", input).Should().Be(0);
            Drive("Close", output).Should().Be(0);
        }
    }

    /// <summary>
    ///  Writes and reads a block of a SCSI disk.
    /// </summary>
    /// <param name="id">The disk's number.</param>
    public void UseScsi(int id)
    {
        byte[] data = [.. Enumerable.Range(0, 512).Select(index => (byte)(index * 7))];
        uint block = _calls.Bytes(data);
        uint status = _calls.Words(0, 0);

        // A program that transfers 128 bytes four times, and one without a loop.
        Transfer(0x0A, 6, _calls.Words(1, Hi(block), Lo(block), 0, 128, 5, -1, -10, 0, 4, 7, 0, 0, 0, 0));
        uint read = _calls.Bytes(new byte[512]);
        Transfer(0x08, 5, _calls.Words(1, Hi(read), Lo(read), 0, 512, 7, 0, 0, 0, 0));
        _calls.BytesAt(read, 512).Should().Equal(data);
        read = _calls.Bytes(new byte[512]);
        Transfer(0x08, 8, _calls.Words(1, Hi(read), Lo(read), 0, 512, 7, 0, 0, 0, 0));
        _calls.BytesAt(read, 512).Should().Equal(data);
        Transfer(0x0A, 9, _calls.Words(1, Hi(block), Lo(block), 0, 512, 7, 0, 0, 0, 0));
        Transfer(0x08, 5, _calls.Words(8, Hi(block), Lo(block), 0, 512, 7, 0, 0, 0, 0));

        Word("SCSIDispatch", 1).Should().Be(0);
        Word("SCSIDispatch", 6, 2).Should().NotBe(0, "there is no disk with the number 6");
        Word("SCSIDispatch", 0);

        void Transfer(int command, int selector, uint program)
        {
            uint bytes = _calls.Words(command << 8, 3, 0x0100);
            Word("SCSIDispatch", 1).Should().Be(0);
            Word("SCSIDispatch", id, 2).Should().Be(0);
            Word("SCSIDispatch", bytes, 6, 3).Should().Be(0);
            Word("SCSIDispatch", program, selector).Should().Be(0);
            Word("SCSIDispatch", 10);
            Word("SCSIDispatch", status, status + 2, 300u, 4).Should().Be(0);
            _calls.LongAt(status).Should().Be(0, "the command is done");
        }
    }

    /// <summary>
    ///  Formats a disk in the external drive, writes, reads and compares, and asks the disks' driver for what it tells. The
    ///  64K ROM's driver doesn't format.
    /// </summary>
    public void UseDisks()
    {
        if (_hasLargeRom)
        {
            // With one side, to take half as long.
            Control(DiskDriver, 6, [1], drive: 2).Should().Be(0);
            Control(DiskDriver, 5, [], drive: 2).Should().Be(0);
        }

        byte[] data = [.. Enumerable.Range(0, 1024).Select(index => (byte)(index * 5))];
        uint first = _calls.Bytes(data);
        uint second = _calls.Bytes(new byte[1024]);
        Drive("Write", DiskDriver, buffer: first, count: 1024, position: 40 * 512, drive: 2).Should().Be(0);
        Drive("Read", DiskDriver, buffer: second, count: 1024, position: 40 * 512, drive: 2).Should().Be(0);
        _calls.BytesAt(second, 1024).Should().Equal(data);
        Drive("Read", DiskDriver, buffer: first, count: 1024, position: 40 * 512, drive: 2, mode: 0x41).Should().Be(0);
        Control(DiskDriver, 9, [0x0101], drive: 2).Should().Be(_hasLargeRom ? 0 : -17, "only the one has a cache");
        Drive("Read", DiskDriver, buffer: second, count: 512, position: 40 * 512, drive: 2).Should().Be(0);
        Drive("Read", DiskDriver, buffer: second, count: 512, position: 41 * 512, drive: 2).Should().Be(0);
        Control(DiskDriver, 9, [0], drive: 2);
        uint status = _calls.Bytes(new byte[24]);
        Status(DiskDriver, 8, status, drive: 2).Should().Be(0);
        Control(DiskDriver, 21, [], drive: 2);
        Control(DiskDriver, 7, [], drive: 2).Should().Be(0);

        // The Plus's disk in the internal drive has two sides, and block 1590 is on the second. The first block tells the
        // driver so.
        uint position = (_hasLargeRom ? 1590u : 790u) * 512;
        Drive("Read", DiskDriver, buffer: second, count: 512, drive: 1).Should().Be(0);
        Drive("Read", DiskDriver, buffer: second, count: 512, position: position, drive: 1).Should().Be(0);
        _calls.BytesAt(second, 512).Should().AllBeEquivalentTo((byte)0x5A);
        // When the motor has gone off, the driver looks for new disks.
        Control(DiskDriver, 7, [], drive: 1).Should().Be(0);
        Wait(milliseconds: 1500);

        // The Plus's ROM doesn't close the driver.
        Drive("Close", DiskDriver).Should().Be(_hasLargeRom ? -24 : 0);
    }

    /// <summary>
    ///  Formats a 1.4 MB disk with the Macintosh SE FDHD's driver, writes to it, reads that back, and asks what the drive
    ///  and its disk are.
    /// </summary>
    /// <param name="drive">The drive's number.</param>
    public void UseHighDensityDisk(int drive)
    {
        const int Blocks = 2880;
        uint second = _calls.Bytes(new byte[1024]);

        // The first call finds out what the disk is, which formatting it goes by.
        Drive("Read", DiskDriver, buffer: second, count: 512, drive: drive).Should().Be(0);
        Control(DiskDriver, 6, [1], drive).Should().Be(0);
        Control(DiskDriver, 5, [], drive).Should().Be(0);

        byte[] data = [.. Enumerable.Range(0, 1024).Select(index => (byte)(index * 7))];
        uint first = _calls.Bytes(data);
        foreach (uint block in (uint[])[17, Blocks - 2])
        {
            Drive("Write", DiskDriver, buffer: first, count: 1024, position: block * 512, drive: drive).Should().Be(0);
            Drive("Read", DiskDriver, buffer: second, count: 1024, position: block * 512, drive: drive).Should().Be(0);
            _calls.BytesAt(second, 1024).Should().Equal(data);
        }

        uint status = _calls.Bytes(new byte[8]);
        uint formats = _calls.Bytes(new byte[8]);
        Status(DiskDriver, 6, status, drive, [4, Hi(formats), Lo(formats)]).Should().Be(0);
        _calls.At(status).Should().Be(1, "it has one format, and the 4 are what there is room for");
        _calls.LongAt(formats).Should().Be(Blocks);
        Status(DiskDriver, 10, status, drive).Should().Be(0);
        _calls.BytesAt(status, 4).Should().Equal([0xFF, 0xFF, 0xFF, 0xFF], "a SuperDrive, MFM, high density and a SWIM");
        Control(DiskDriver, 23, [], drive).Should().Be(0);
    }

    /// <summary>
    ///  Writes to a Hard Disk 20 with the disks' driver, reads that back, has the disk check itself, and fails to read
    ///  past its end. It must come before <see cref="UseDisks"/>, which closes the driver.
    /// </summary>
    /// <param name="drive">The disk's drive number.</param>
    /// <param name="blocks">How many blocks the disk has.</param>
    public void UseHardDisk(int drive, uint blocks)
    {
        byte[] data = [.. Enumerable.Range(0, 1024).Select(index => (byte)(index * 3))];
        uint first = _calls.Bytes(data);
        uint second = _calls.Bytes(new byte[1024]);
        Drive("Write", DiskDriver, buffer: first, count: 1024, position: 40 * 512, drive: drive).Should().Be(0);
        Drive("Read", DiskDriver, buffer: second, count: 1024, position: 40 * 512, drive: drive).Should().Be(0);
        _calls.BytesAt(second, 1024).Should().Equal(data);
        Control(DiskDriver, 5, [], drive: drive).Should().Be(0, "it checks itself");
        int error = Drive("Read", DiskDriver, buffer: second, count: 1024, position: (blocks - 1) * 512, drive: drive);
        error.Should().Be(-19, "that is readErr: the second block isn't there");
    }

    /// <summary>
    ///  Removes the disks' driver, which <see cref="UseDisks"/> has closed.
    /// </summary>
    public void RemoveDisks() => System("DrvrRemove", d0: Error(DiskDriver)).D0.Should().Be(0);

    // The Time Manager's variables' address, with the current task's in their second long.
    private const uint TimeManager = 0xB30;

    private uint _request;

    private static int Hi(uint value) => (int)(value >> 16);

    private static int Lo(uint value) => (int)(value & 0xFFFF);

    // Lets time pass, and then waits until no interrupt's routine runs, so that the next call can.
    private void Wait(int milliseconds)
    {
        checker.RunFor((ulong)milliseconds * MacintoshMachine.ClocksPerSecond / 1000);
        while (machine.Processor.Registers.ProgramCounter is < 0x6_0000 or >= 0x6_1000) { checker.Step(); }
    }

    private uint Ticks() => _calls.LongAt(0x16A);

    // Opens a driver, and gives the error and its number.
    private (int Error, int Number) Open(string name)
    {
        _request = _calls.Bytes(new byte[80]);
        _calls.SetLong(_request + 18, _calls.Text(name));
        int error = (short)System("Open", _request).D0;
        return (error, _calls.At(_request + 24));
    }

    // Reads, writes or closes with a driver, and gives the error, or 0 for a call that goes on.
    private int Drive(
        string trap,
        int driver,
        uint buffer = 0,
        int count = 0,
        uint position = 0,
        int drive = 0,
        int mode = 1,
        bool isLater = false)
    {
        uint before = _request;
        uint request = _calls.Bytes(new byte[80]);
        _calls.SetLong(request + 22, (uint)(drive << 16 | (driver & 0xFFFF)));
        _calls.SetLong(request + 32, buffer);
        _calls.SetLong(request + 36, (uint)count);
        _calls.SetLong(request + 44, (uint)(mode << 16) | position >> 16);
        _calls.SetLong(request + 48, position << 16);
        _request = isLater ? request : before;
        return (short)_calls.Registers(Trap(trap) | (isLater ? 0x400 : 0), request).D0;
    }

    private int Control(int driver, int code, params int[] parameters) => Control(driver, code, parameters, drive: 0);

    private int Control(int driver, int code, int[] parameters, int drive)
    {
        uint request = _calls.Bytes(new byte[80]);
        _calls.SetLong(request + 22, (uint)(drive << 16 | (driver & 0xFFFF)));
        BinaryPrimitives.WriteInt16BigEndian(machine.Bus.Ram[((int)request + 26)..], (short)code);
        SetParameters(request, parameters);
        return (short)_calls.Registers(Trap("Control"), request).D0;
    }

    // Puts the words of a control or status call into its request.
    private void SetParameters(uint request, int[] parameters)
    {
        for (int index = 0; index < parameters.Length; index++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(
                machine.Bus.Ram[((int)request + 28 + 2 * index)..],
                (ushort)parameters[index]);
        }
    }

    // Gets the first 6 bytes of what a driver tells.
    private int Status(int driver, int code, uint to, int drive = 0, params int[] parameters)
    {
        uint request = _calls.Bytes(new byte[80]);
        _calls.SetLong(request + 22, (uint)(drive << 16 | (driver & 0xFFFF)));
        BinaryPrimitives.WriteInt16BigEndian(machine.Bus.Ram[((int)request + 26)..], (short)code);
        SetParameters(request, parameters);
        int error = (short)_calls.Registers(Trap("Status"), request).D0;
        machine.Bus.Ram.Slice((int)request + 28, 6).CopyTo(machine.Bus.Ram[(int)to..]);
        return error;
    }
}
