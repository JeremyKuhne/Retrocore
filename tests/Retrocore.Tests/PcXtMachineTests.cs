// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC XT: its switches, its ROMs, and its fixed disk adapter with IBM's BIOS, on the SDK's builds of the ROMs,
///  which are byte for byte the dumps.
/// </summary>
[TestClass]
public sealed class PcXtMachineTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");

    /// <summary>
    ///  The one block of switches comes in two halves on port C, the one that bit 3 of port B chooses, and the keyboard's
    ///  port never has them.
    /// </summary>
    /// <param name="ram">The kilobytes of memory.</param>
    /// <param name="drives">The diskette drives.</param>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="low">Switches 1 to 4.</param>
    /// <param name="high">Switches 5 to 8.</param>
    [TestMethod]
    [DataRow(640, 1, PcAdapter.Cga, 0xD, 0x2)]
    [DataRow(128, 2, PcAdapter.Mda, 0x5, 0x7)]
    [DataRow(192, 4, PcAdapter.Ega, 0x9, 0xC)]
    public void TheSwitchesComeInTwoHalves(int ram, int drives, PcAdapter adapter, int low, int high)
    {
        PcMachine machine = new(
            PcSdkModules.BuildXt(Inputs, adapter),
            new() { Model = PcModel.Ibm5160, RamKilobytes = ram, Drives = new PcDriveKind[drives], Adapter = adapter });

        PcMachineTests.Write(machine, 0x63, 0x99);
        PcMachineTests.Write(machine, 0x61, 0x00);
        (PcMachineTests.Read(machine, 0x62) & 0x0F).Should().Be(low);
        PcMachineTests.Write(machine, 0x61, 0x08);
        (PcMachineTests.Read(machine, 0x62) & 0x0F).Should().Be(high);
        PcMachineTests.Write(machine, 0x61, 0x80);
        PcMachineTests.Read(machine, 0x60).Should().Be(0xFF, "there are no switches on port A");
    }

    /// <summary>
    ///  It has no cassette, its ROM fills the last 64K, and it takes only its own ROMs, memory and drives.
    /// </summary>
    [TestMethod]
    public void TheBoardIsAnXts()
    {
        PcRoms roms = PcSdkModules.BuildXt(Inputs);
        PcMachine machine = new(roms, new() { Model = PcModel.Ibm5160 });
        machine.CassetteDrive.Should().BeNull();
        machine.Devices.OfType<PcCassetteDrive>().Should().BeEmpty();
        ((IMachine)machine).Id.Should().Be("ibmpcxt");
        machine.Bus.AreaAt(0xF_0000).Should().Be(PcMemoryArea.Rom);
        machine.Bus.AreaAt(0xC_8000).Should().Be(PcMemoryArea.Empty);
        machine.Bus.Peek(0xF_FFFE).Should().Be(0xFE, "programs know an XT by it");

        Action pcWithXtRoms = () => _ = new PcMachine(roms, new());
        Action xtWithPcRoms = () => _ = new PcMachine(PcSdkModules.Build(Inputs), new() { Model = PcModel.Ibm5160 });
        Action noDrive = () => _ = new PcMachine(roms, new() { Model = PcModel.Ibm5160, Drives = [] });
        Action littleRam = () => _ = new PcMachine(roms, new() { Model = PcModel.Ibm5160, RamKilobytes = 64 });
        pcWithXtRoms.Should().Throw<ArgumentException>();
        xtWithPcRoms.Should().Throw<ArgumentException>();
        noDrive.Should().Throw<ArgumentOutOfRangeException>();
        littleRam.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  With nothing to start from, the BIOS finds all of the memory and no fault, and starts Cassette BASIC. That of 1986
    ///  finds the 101-key keyboard too.
    /// </summary>
    /// <param name="is1986">Whether the XT is of 1986.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void CassetteBasicStarts(bool is1986)
    {
        PcMachine machine = Start(hasFixedDisks: false, is1986);
        PcMachineTests.RunUntil(machine, "Ok");
        PcMachineTests.Screen(machine).Should().Contain(line => line.StartsWith("Version C1.10", StringComparison.Ordinal));
        (machine.Bus.Peek(0x413) | (machine.Bus.Peek(0x414) << 8)).Should().Be(256);
        machine.Bus.Keyboard.SetKey(PcKey.Up, down: true);
        machine.Run(PcTiming.ClockHertz / 10);
        machine.Bus.Keyboard.SetKey(PcKey.Up, down: false);
        PcMachineTests.Type(machine, "print 6*7\r");
        PcMachineTests.RunUntil(machine, " 42");
        (machine.Bus.Peek(0x496) & 0x10).Should().Be(is1986 ? 0x10 : 0, "the code for the cursor key tells");
    }

    /// <summary>
    ///  Each key of the 101-key keyboard sends its codes going down and coming up, with a shift's around those of a key
    ///  that an 83-key keyboard has only on its keypad.
    /// </summary>
    /// <param name="held">The keys already down, or Num Lock, which is pressed and let go.</param>
    /// <param name="key">The key.</param>
    /// <param name="down">Its codes going down.</param>
    /// <param name="up">Its codes coming up.</param>
    [TestMethod]
    [DataRow(new PcKey[0], PcKey.A, "1E", "9E")]
    [DataRow(new PcKey[0], PcKey.F11, "57", "D7")]
    [DataRow(new PcKey[0], PcKey.RightControl, "E01D", "E09D")]
    [DataRow(new PcKey[0], PcKey.Up, "E048", "E0C8")]
    [DataRow(new[] { PcKey.NumLock }, PcKey.Up, "E02AE048", "E0C8E0AA")]
    [DataRow(new[] { PcKey.LeftShift }, PcKey.Up, "E0AAE048", "E0C8E02A")]
    [DataRow(new[] { PcKey.LeftShift, PcKey.RightShift }, PcKey.Delete, "E0AAE0B6E053", "E0D3E02AE036")]
    [DataRow(new[] { PcKey.NumLock, PcKey.LeftShift }, PcKey.Up, "E048", "E0C8")]
    [DataRow(new[] { PcKey.NumLock, PcKey.LeftShift }, PcKey.KeypadSlash, "E0AAE035", "E0B5E02A")]
    [DataRow(new[] { PcKey.NumLock }, PcKey.KeypadSlash, "E035", "E0B5")]
    [DataRow(new[] { PcKey.RightShift }, PcKey.KeypadSlash, "E0B6E035", "E0B5E036")]
    [DataRow(new PcKey[0], PcKey.PrintScreenKey, "E02AE037", "E0B7E0AA")]
    [DataRow(new[] { PcKey.Control }, PcKey.PrintScreenKey, "E037", "E0B7")]
    [DataRow(new[] { PcKey.RightAlt }, PcKey.PrintScreenKey, "54", "D4")]
    [DataRow(new PcKey[0], PcKey.Pause, "E11D45E19DC5", "")]
    [DataRow(new[] { PcKey.Control }, PcKey.Pause, "E046E0C6", "")]
    public void The101KeyKeyboardSendsItsCodes(PcKey[] held, PcKey key, string down, string up)
    {
        PcKeyboard keyboard = new(PcKeyboardModel.Keys101);
        foreach (PcKey other in held)
        {
            keyboard.SetKey(other, down: true);
            if (other == PcKey.NumLock) { keyboard.SetKey(other, down: false); }
        }

        Codes(keyboard);
        keyboard.SetKey(key, down: true);
        Codes(keyboard).Should().Be(down);
        keyboard.SetKey(key, down: false);
        Codes(keyboard).Should().Be(up);

        PcKeyboard first = new();
        first.SetKey(PcKey.Up, down: true);
        first.Pending.Should().Be(0, "an 83-key keyboard has no such key");
    }

    /// <summary>
    ///  The BIOS of 1986 starts from a 720K diskette and reads its last sector.
    /// </summary>
    [TestMethod]
    public void A720KDisketteStarts()
    {
        PcMachine machine = new(
            PcSdkModules.BuildXt(Inputs, is1986: true),
            new()
            {
                Model = PcModel.Ibm5160,
                RamKilobytes = 256,
                Drives = [PcDriveKind.Inch35],
                Keyboard = PcKeyboardModel.Keys101
            });

        SkipMemoryTest(machine);
        byte[] first = new byte[512];
        ReadOnlySpan<byte> program =
        [
            0xB8, 0x01, 0x02,             // MOV AX,0201h    ; read a sector
            0xBB, 0x00, 0x7E,             // MOV BX,7E00h
            0xB9, 0x09, 0x4F,             // MOV CX,4F09h    ; cylinder 79, sector 9
            0xBA, 0x00, 0x01,             // MOV DX,0100h    ; head 1, drive 0
            0xCD, 0x13,                   // INT 13h
            0x72, 0xF0,                   // JC start
            0xF4,                         // halt: HLT
            0xEB, 0xFD                    // JMP halt
        ];

        program.CopyTo(first);
        first[510] = 0x55;
        first[511] = 0xAA;
        byte[] last = new byte[512];
        Array.Fill(last, (byte)0xE5);
        FloppyDisk disk = new();
        for (int index = 0; index < 80 * 2 * 9; index++)
        {
            (byte cylinder, byte side, byte sector) = ((byte)(index / 18), (byte)(index / 9 % 2), (byte)((index % 9) + 1));
            byte[] data = index switch
            {
                0 => first,
                (80 * 2 * 9) - 1 => last,
                _ => new byte[512]
            };

            disk.Add(cylinder, side, new(cylinder, side, sector, data, doubleDensity: true));
        }

        machine.Bus.Diskettes.Slots[0].Insert(disk, "disk.img", "img");
        for (int tenth = 0; tenth < 250 && machine.Bus.Peek(0x7E00 + 511) != last[511]; tenth++)
        {
            machine.Run(PcTiming.ClockHertz / 10);
        }

        machine.Run(PcTiming.ClockHertz / 10);
        Enumerable.Range(0, 512).Select(index => machine.Bus.Peek((uint)(0x7E00 + index))).Should().Equal(last);
    }

    /// <summary>
    ///  Without a drive, IBM's adapter shows error 1701, and the XT waits for F1, and goes on.
    /// </summary>
    [TestMethod]
    public void AnAdapterWithoutADriveIsAFault()
    {
        PcMachine machine = Start(hasFixedDisks: true);
        PcMachineTests.RunUntil(machine, "1701");
        PcMachineTests.RunUntil(machine, "ERROR. (RESUME = \"F1\" KEY)");
        machine.Bus.Keyboard.SetKey(PcKey.F1, down: true);
        machine.Run(PcTiming.ClockHertz / 10);
        machine.Bus.Keyboard.SetKey(PcKey.F1, down: false);
        PcMachineTests.RunUntil(machine, "Ok");
    }

    /// <summary>
    ///  The adapter's BIOS starts the sector at the front of a hard disk, whose program writes one and reads it back by
    ///  interrupt <c>13h</c>.
    /// </summary>
    /// <param name="is1986">Whether the XT is of 1986, whose adapter has the ROM of 1985.</param>
    /// <param name="size">The size of the disk.</param>
    /// <param name="cylinders">Its cylinders.</param>
    [TestMethod]
    [DataRow(false, "10MB", 306)]
    [DataRow(true, "10MB", 306)]
    [DataRow(true, "20MB", 615)]
    public void TheHardDiskStarts(bool is1986, string size, int cylinders)
    {
        PcMachine machine = Start(hasFixedDisks: true, is1986);
        XtFixedDisk drive = FirstDrive(machine);
        IBlockDevice blank = (IBlockDevice)drive.CreateBlank(size, size: null);
        drive.Mount((IMedium)blank, "disk.img", "img");
        (drive.Cylinders, drive.Heads).Should().Be((cylinders, 4));
        byte[] sector = new byte[512];
        ReadOnlySpan<byte> program =
        [
            0xB8, 0x01, 0x03,             // MOV AX,0301h    ; write a sector
            0xBB, 0x00, 0x7C,             // MOV BX,7C00h
            0xB9, 0x02, 0x05,             // MOV CX,0502h    ; cylinder 5, sector 2
            0xBA, 0x80, 0x03,             // MOV DX,0380h    ; head 3, drive 80h
            0xCD, 0x13,                   // INT 13h
            0x72, 0x0E,                   // JC halt
            0xB8, 0x01, 0x02,             // MOV AX,0201h    ; read it
            0xBB, 0x00, 0x7E,             // MOV BX,7E00h
            0xCD, 0x13,                   // INT 13h
            0x72, 0x04,                   // JC halt
            0xFE, 0x06, 0x00, 0x05,       // INC BYTE [0500h]
            0xF4,                         // halt: HLT
            0xEB, 0xFD                    // JMP halt
        ];

        program.CopyTo(sector);
        sector[510] = 0x55;
        sector[511] = 0xAA;
        blank.WriteBlock(0, sector);

        byte before = machine.Bus.Peek(0x500);
        for (int tenth = 0; tenth < 250 && machine.Bus.Peek(0x500) == before; tenth++)
        {
            machine.Run(PcTiming.ClockHertz / 10);
        }

        machine.Bus.Peek(0x475).Should().Be(1, "the BIOS counts the drives");
        machine.Bus.Peek(0x500).Should().NotBe(before, "the sector ran");
        Enumerable.Range(0, 512).Select(index => machine.Bus.Peek((uint)(0x7E00 + index))).Should().Equal(sector);
        byte[] written = new byte[512];
        blank.ReadBlock((uint)((((5 * 4) + 3) * 17) + 1), written);
        written.Should().Equal(sector);
    }

    /// <summary>
    ///  PC DOS 2.10, the XT's, makes a partition on the 10 MB drive, formats it, and starts from it.
    /// </summary>
    [TestMethod]
    public void PcDosStartsFromTheHardDisk()
    {
        PcMachine machine = Start(hasFixedDisks: true);
        XtFixedDisk drive = FirstDrive(machine);
        drive.Mount(drive.CreateBlank("10MB", size: null), "disk.img", "img");
        PcMachineTests.Insert(machine, 0, "pcdos210-disk1.img");
        StartDos();

        // A partition of 40 cylinders, as FORMAT reads all of it, and the active one.
        PcMachineTests.Type(machine, "fdisk\r");
        Answer("Enter choice", "1\r");
        Answer("the entire fixed", "n\r");
        Answer("Enter partition size", "40\r");
        Answer("Enter starting cylinder", "0\r");
        WaitFor("created");
        PcMachineTests.Type(machine, "\x1B");
        Answer("Enter choice", "2\r");
        Answer("want to make active", "1\r");
        WaitFor("made active");

        Restart();
        StartDos();
        PcMachineTests.Type(machine, "format c:/s\r");
        Answer("Press any key", "\r");
        WaitFor("System transferred");
        machine.Run(3 * PcTiming.ClockHertz);
        machine.Bus.Diskettes.Slots[0].Eject();
        Restart();
        StartDos("C>");
        PcMachineTests.Type(machine, "dir\r");
        WaitFor("COMMAND  COM");

        void StartDos(string prompt = "A>")
        {
            Answer("Enter new date", "\r");
            Answer("Enter new time", "\r");
            WaitFor(prompt);
        }

        void Restart()
        {
            for (uint cell = 0; cell < 80 * 25; cell++)
            {
                machine.Bus.Poke(0xB8000 + (cell * 2), (byte)' ');
            }

            machine.Reset();
            SkipMemoryTest(machine);
        }

        void Answer(string question, string answer)
        {
            WaitFor(question);
            PcMachineTests.Type(machine, answer);
        }

        void WaitFor(string text)
        {
            for (int step = 0; step < 900; step++)
            {
                if (Array.Exists(PcMachineTests.Screen(machine), line => line.Contains(text))) { return; }
                machine.Run(PcTiming.ClockHertz / 10);
            }

            Assert.Fail($"\"{text}\" didn't come:\n{string.Join('\n', PcMachineTests.Screen(machine))}");
        }
    }

    private static XtFixedDisk FirstDrive(PcMachine machine) =>
        machine.Bus.FixedDisks?.Drives[0] ?? throw new AssertFailedException("There is no adapter.");

    // What a keyboard sends, in hexadecimal.
    private static string Codes(PcKeyboard keyboard)
    {
        List<byte> codes = [];
        while (keyboard.Pending != 0)
        {
            while (!keyboard.Interrupt) { keyboard.Clock(); }
            codes.Add(keyboard.Data);
            keyboard.Clear = true;
            keyboard.Clear = false;
        }

        return Convert.ToHexString([.. codes]);
    }

    private static PcMachine Start(bool hasFixedDisks, bool is1986 = false)
    {
        PcMachine machine = new(
            PcSdkModules.BuildXt(Inputs, hasFixedDisks: hasFixedDisks, is1986: is1986),
            new()
            {
                Model = PcModel.Ibm5160,
                RamKilobytes = 256,
                Drives = [PcDriveKind.Inch525],
                Keyboard = is1986 ? PcKeyboardModel.Keys101 : PcKeyboardModel.Keys83
            });

        SkipMemoryTest(machine);
        return machine;
    }

    // As after Ctrl+Alt+Del.
    private static void SkipMemoryTest(PcMachine machine)
    {
        machine.Bus.Poke(0x472, 0x34);
        machine.Bus.Poke(0x473, 0x12);
    }
}
