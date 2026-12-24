// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Apple's Hard Disk 20 on the Macintosh's external drive port: the places for it, the chain it makes with others and
///  with the floppy drive, and the messages of the <em>Rigid Disk Interface Spec</em>; and Macintoshes that start from
///  it.
/// </summary>
[TestClass]
public sealed class MacHardDisk20Tests
{
    private const int BlockGroups = 77;
    private const int DataStart = 26;
    private const byte Failed = 0x81;

    /// <summary>
    ///  Each model has a place at first but the 128K, and as many as its driver looks for.
    /// </summary>
    [TestMethod]
    public void PlacesAreTheDrivers()
    {
        (MacModel Model, int Most)[] models =
        [
            (MacModel.Mac128K, 0),
            (MacModel.Mac512K, 4),
            (MacModel.Mac512KEnhanced, 4),
            (MacModel.MacPlus, 4),
            (MacModel.MacSE, 2)
        ];

        foreach ((MacModel model, int most) in models)
        {
            byte[] transceiver = model.IsSE ? new byte[1024] : [];
            MacDrives drives = new MacBus(model, new byte[model.RomSize], ramSize: null, transceiver).Drives;
            drives.MostHardDisks.Should().Be(most, model.Name);
            drives.HardDisks.Count.Should().Be(Math.Min(most, 1), model.Name);
            drives.SetHardDiskCount(most);
            drives.HardDisks.Select(disk => disk.Id).Should().Equal(Enumerable.Range(0, most).Select(i => $"hd20-{i}"));
            ((Action)(() => drives.SetHardDiskCount(most + 1))).Should().Throw<ArgumentOutOfRangeException>();
            ((Action)(() => drives.SetHardDiskCount(-1))).Should().Throw<ArgumentOutOfRangeException>();
        }
    }

    /// <summary>
    ///  The first disk answers when the port is enabled, each pulse of phase 3 goes on to the next, and after the last
    ///  comes the floppy drive, which doesn't take the pulse for a command; a place without a disk isn't in the chain.
    /// </summary>
    [TestMethod]
    public void PulsesGoDownTheChain()
    {
        MacDrives drives = new MacBus(MacModel.Mac512K, new byte[MacModel.Mac512K.RomSize]).Drives;
        drives.HasExternal = true;
        drives.External.Insert((DiskCopyImage)drives.External.CreateBlank("400K", size: null));
        drives.SetHardDiskCount(3);
        drives.HardDisks[0].Insert(new(new byte[512], isReadOnly: false));
        drives.HardDisks[2].Insert(new(new byte[1024], isReadOnly: false));

        // What the driver asks: 7 is 1 for no 400K drive, 6 is 1 for no 800K one, and 5 is 0 for a hard disk.
        string Kind() => string.Concat(new[] { 7, 6, 5 }.Select(phases =>
        {
            drives.SetLines(phases, drive: 2);
            return drives.Sense ? '1' : '0';
        }));

        void Pulse()
        {
            // With all three lines on and SEL off, as the ROM does it. To a floppy drive that says to eject the disk.
            drives.Select(select: false);
            drives.SetLines(phases: 7 | 8, drive: 2);
            drives.SetLines(phases: 7, drive: 2);
            drives.Select(select: true);
        }

        Kind().Should().Be("110");
        Pulse();
        Kind().Should().Be("110", "the third place has the other disk");
        Pulse();
        Kind()[0].Should().Be('0', "the floppy drive is there");
        drives.External.Disk.Should().NotBeNull("the pulse was the last hard disk's");

        drives.SetLines(phases: 7, drive: 0);
        Kind().Should().Be("110", "the port has been off");
        drives.HardDisks[0].Eject();
        drives.SetLines(phases: 7, drive: 0);
        drives.SetLines(phases: 7, drive: 2);
        Pulse();
        Kind()[0].Should().Be('0', "only one disk is left");
        drives.HasExternal = false;
        Kind()[0].Should().Be('1', "nothing is there");
    }

    /// <summary>
    ///  A read's blocks come one by one, in the order asked, and the Macintosh may stop any of them for a while.
    /// </summary>
    [TestMethod]
    public void BlocksAreRead()
    {
        (MacDrives drives, MemoryBlockDevice disk, byte[] data) = Connect();
        MacHardDisk20Host host = new(drives);
        host.Send([0x00, 3, 0, 0, 5, 0], BlockGroups);
        for (int block = 5; block < 8; block++)
        {
            byte[] answer = host.Receive(BlockGroups, holdAfter: block - 5);
            answer[..DataStart].Should().Equal([0x80, (byte)(8 - block), 0, .. new byte[DataStart - 3]]);
            answer[DataStart..].Should().Equal(data[(block * 512)..((block + 1) * 512)]);
            drives.HardDisks[0].LastBlock.Should().Be(block);
        }

        drives.HardDisks[0].Activity.Should().Be(DeviceActivity.Reading);

        // The blocks end within the read.
        host.Send([0x00, 9, 0, 0, 15, 0], BlockGroups);
        host.Receive(BlockGroups)[..3].Should().Equal(0x80, 9, 0);
        host.Receive(BlockGroups)[..3].Should().Equal(0x80, 8, Failed);
        drives.Wait(clocks: 1_000_000);
        drives.Sense.Should().BeTrue("an error ends the command");
        disk.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  A write's first block comes with the command, and the others each with a message that says how many are left.
    /// </summary>
    [TestMethod]
    public void BlocksAreWritten()
    {
        (MacDrives drives, MemoryBlockDevice disk, byte[] data) = Connect();
        MacHardDisk20Host host = new(drives);
        byte[] first = [.. Enumerable.Range(0, 512).Select(index => (byte)(index * 7))];
        byte[] second = [.. first.Reverse()];
        byte[] tags = [.. Enumerable.Repeat((byte)0xE5, 20)];
        host.Send([0x01, 2, 0, 0, 9, 0, .. tags, .. first], answerGroups: 1, holdAfter: 30);
        host.Receive(groups: 1).Should().Equal(0x81, 2, 0, 0, 0, 0);
        host.Send([0x41, 1, 0, 0, 0, 0, .. tags, .. second], answerGroups: 1);
        host.Receive(groups: 1).Should().Equal(0x81, 1, 0, 0, 0, 0);
        byte[] block = new byte[512];
        disk.ReadBlock(9, block);
        block.Should().Equal(first);
        disk.ReadBlock(10, block);
        block.Should().Equal(second);
        disk.ReadBlock(11, block);
        block.Should().Equal(data[(11 * 512)..(12 * 512)]);
        drives.HardDisks[0].Activity.Should().Be(DeviceActivity.Writing);

        // One more than there are is not understood, and a locked disk and one block too far fail.
        host.Send([0x41, 0, 0, 0, 0, 0, .. tags, .. second], answerGroups: 1);
        host.Receive(groups: 1)[0].Should().Be(0x7F);
        host.Send([0x02, 1, 0, 0, 16, 0, .. tags, .. first], answerGroups: 1);
        host.Receive(groups: 1).Should().Equal(0x82, 1, Failed, 0, 0, 0);
        disk.IsWriteProtected = true;
        host.Send([0x02, 1, 0, 0, 3, 0, .. tags, .. first], answerGroups: 1);
        host.Receive(groups: 1).Should().Equal(0x82, 1, Failed, 0, 0, 0);
        host.Send([0x19, 0, 0, 0, 0, 0], answerGroups: 1);
        host.Receive(groups: 1).Should().Equal(0x99, 0, Failed, 0, 0, 0);
        disk.ReadBlock(3, block);
        block.Should().Equal(data[(3 * 512)..(4 * 512)]);
    }

    /// <summary>
    ///  The disk says what it is, in as many groups as it is asked for, formats and checks, takes no message with a
    ///  wrong sum, and has nothing to tell a diagnostic.
    /// </summary>
    [TestMethod]
    public void OtherCommands()
    {
        (MacDrives drives, MemoryBlockDevice disk, _) = Connect();
        MacHardDisk20Host host = new(drives);
        host.Send([0x03, 0, 0, 0, 0, 0], answerGroups: 49);
        byte[] state = host.Receive(groups: 49);
        state[..18].Should().Equal(0x83, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0xE6, 0, 0, 16, 0, 0, 0, 0);
        state[70..326].Should().Contain(0x7F, "that is the icon and its mask");
        state[326..].Should().OnlyContain(value => value == 0);
        disk.IsWriteProtected = true;
        host.Send([0x03, 0, 0, 0, 0, 0], answerGroups: 2);
        host.Receive(groups: 2)[10].Should().Be(0xCE);
        disk.IsWriteProtected = false;

        host.Send([0x1A, 0, 0, 0, 0, 0], answerGroups: 1);
        host.Receive(groups: 1).Should().Equal(0x9A, 0, 0, 0, 0, 0);
        disk.IsDirty.Should().BeFalse();
        host.Send([0x19, 0, 0, 0, 0, 0], answerGroups: 1);
        host.Receive(groups: 1).Should().Equal(0x99, 0, 0, 0, 0, 0);
        byte[] last = new byte[512];
        disk.ReadBlock(15, last);
        last.Should().OnlyContain(value => value == 0);

        host.Send([0x04, 0, 0, 0, 0, 0], answerGroups: 7);
        host.Receive(groups: 7).Should().Equal([0x84, .. new byte[47]]);
        host.Send([0x55, 0, 0, 0, 0, 0], answerGroups: 1);
        host.Receive(groups: 1)[0].Should().Be(0x7F);
        host.Send([0x01, 1, 0, 0, 3, 0], answerGroups: 1);
        host.Receive(groups: 1)[0].Should().Be(0x7F, "it has no block, so it is too short");
        host.Send([0x1A, 0, 0, 0, 0, 0], answerGroups: 1, error: 1);
        host.Receive(groups: 1)[0].Should().Be(0x7F, "the sum is wrong");
        host.Send([0x00, 0, 0, 0, 0, 0], answerGroups: 1);
        host.Receive(groups: 1)[..3].Should().Equal(0x80, 0, Failed);
    }

    /// <summary>
    ///  A reset makes the disk forget what it does and look busy for some seconds; an answer waits while the
    ///  port is off.
    /// </summary>
    [TestMethod]
    public void ResetTakesTime()
    {
        (MacDrives drives, _, _) = Connect();
        MacHardDisk20Host host = new(drives);
        host.Send([0x00, 1, 0, 0, 5, 0], BlockGroups);
        drives.SetLines(phases: (int)MacHardDisk20Line.Idle, drive: 0);
        drives.Wait(clocks: 1_000_000);
        host.Go(MacHardDisk20Line.Idle);
        drives.Sense.Should().BeFalse("it has the block");
        host.Go(MacHardDisk20Line.Reset);
        drives.Sense.Should().BeTrue();
        host.Go(MacHardDisk20Line.Idle);
        drives.Wait(2 * MacintoshMachine.ClocksPerSecond);
        drives.Sense.Should().BeFalse("it tests itself");
        host.Go(MacHardDisk20Line.Host);
        drives.Sense.Should().BeTrue("it can't take a message yet");
        drives.Wait(2 * MacintoshMachine.ClocksPerSecond);
        drives.Sense.Should().BeFalse("now it can");
        host.Go(MacHardDisk20Line.Idle);
        drives.Sense.Should().BeTrue();
        host.Send([0x1A, 0, 0, 0, 0, 0], answerGroups: 1);
        host.Receive(groups: 1)[0].Should().Be(0x9A);
    }

    /// <summary>
    ///  A disk that comes or goes leaves the port with the one that has it, and an answer that has begun is dropped
    ///  when the Macintosh goes idle. When the disk with the port is taken out or changed, no other one gets the port, or
    ///  what was meant for it.
    /// </summary>
    [TestMethod]
    public void ChangesLeaveThePort()
    {
        (MacDrives drives, _, byte[] data) = Connect();
        drives.HasExternal = true;
        drives.SetHardDiskCount(3);
        MemoryBlockDevice second = new([.. data.Reverse()], isReadOnly: false);
        drives.HardDisks[1].Insert(second);
        MacHardDisk20Host host = new(drives);
        host.Go(MacHardDisk20Line.Idle);
        drives.SetLines(phases: (int)MacHardDisk20Line.Idle | 8, drive: 2);
        host.Go(MacHardDisk20Line.Idle);

        host.Send([0x00, 1, 0, 0, 0, 0], BlockGroups);
        drives.HardDisks[2].Insert(new(new byte[512], isReadOnly: false));
        drives.HardDisks[0].Eject();
        host.Receive(BlockGroups)[DataStart..].Should().Equal(data.Reverse().Take(512));
        drives.HardDisks[0].Insert(new(data, isReadOnly: false));

        host.Send([0x00, 1, 0, 0, 1, 0], BlockGroups);
        drives.Wait(clocks: 1_000_000);
        host.Go(MacHardDisk20Line.Host);
        host.Go(MacHardDisk20Line.Data);
        host.Go(MacHardDisk20Line.Hold);
        for (int cell = 0; cell < 100; cell++) { drives.Read(clocks: 16, out _); }
        host.Go(MacHardDisk20Line.Idle);
        drives.Sense.Should().BeTrue("the answer was given up");

        drives.HardDisks[1].Insert(new(data, isReadOnly: false));
        host.Go(MacHardDisk20Line.Host);
        drives.Sense.Should().BeTrue("nothing has the port");
        host.Go(MacHardDisk20Line.IsFloppyDrive);
        drives.Sense.Should().BeTrue("nor has the floppy drive");
        drives.SetLines(phases: (int)MacHardDisk20Line.IsFloppyDrive, drive: 0);
        host.Go(MacHardDisk20Line.IsFloppyDrive);
        drives.Sense.Should().BeFalse("the first one does when it is enabled anew");
    }

    /// <summary>
    ///  Nothing on the lines stops the disk for good: after a reset it answers again.
    /// </summary>
    [TestMethod]
    public void NoiseDoesNoHarm()
    {
        (MacDrives drives, _, _) = Connect();
        MacHardDisk20Host host = new(drives);
        Random random = new(20);
        for (int step = 0; step < 200_000; step++)
        {
            switch (random.Next(20))
            {
                case 0:
                    drives.SetLines(random.Next(random.Next(4) == 0 ? 8 : 4), random.Next(8) == 0 ? 0 : 2);
                    break;
                case < 6:
                    drives.Read(random.Next(1, 40), out _);
                    break;
                case 6:
                    drives.Wait((ulong)random.Next(20_000));
                    break;
                default:
                    drives.Write(random.Next(1, 40), random.Next(2) == 0);
                    break;
            }
        }

        host.Go(MacHardDisk20Line.Reset);
        host.Go(MacHardDisk20Line.Idle);
        drives.Wait(4 * MacintoshMachine.ClocksPerSecond);
        host.Send([0x1A, 0, 0, 0, 0, 0], answerGroups: 1);
        host.Receive(groups: 1)[0].Should().Be(0x9A);
    }

    /// <summary>
    ///  The ROMs with the driver start from the second hard disk in the chain when the first has no boot blocks.
    /// </summary>
    /// <param name="machineId">The machine.</param>
    [TestMethod]
    [DataRow("mac512ke")]
    [DataRow("macplus")]
    [DataRow("macse")]
    public void RomStartsFromTheDisk(string machineId)
    {
        MacModel model = machineId switch
        {
            "mac512ke" => MacModel.Mac512KEnhanced,
            "macplus" => MacModel.MacPlus,
            _ => MacModel.MacSE
        };

        MacintoshMachine machine = MacRoms.LoadMachine(model);
        MacDrives drives = machine.Bus.Drives;
        drives.SetHardDiskCount(2);
        drives.HardDisks[0].Insert(new(new byte[64 * 512], isReadOnly: false));

        // The ROM reads two blocks, and goes to the second word: BRA to itself, for a version of $44.
        byte[] data = new byte[64 * 512];
        ((byte[])[0x4C, 0x4B, 0x60, 0xFE, 0, 0, 0x44]).CopyTo(data, 0);
        drives.HardDisks[1].Insert(new(data, isReadOnly: false));
        bool Started() => machine.Processor.Registers.ProgramCounter is uint address
            && address < machine.Bus.Ram.Length - 4
            && machine.Bus.Ram[(int)address - 2] == 0x4C
            && machine.Bus.Ram[(int)address] == 0x60
            && machine.Bus.Ram[(int)address + 1] == 0xFE;

        for (int second = 0; second < 60 && !Started(); second++) { machine.Run(MacintoshMachine.ClocksPerSecond); }
        Started().Should().BeTrue();
        drives.HardDisks[0].LastBlock.Should().NotBeNull();
    }

    /// <summary>
    ///  Apple's Hard Disk 20 Startup disk loads its driver on the 512K, whose ROM has none, and reads the disk.
    /// </summary>
    [TestMethod]
    public void StartupDiskLoadsTheDriver()
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.Mac512K);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip("hd20-startup.img");
        MacHardDisk20Slot place = machine.Bus.Drives.HardDisks[0];
        place.Insert((MemoryBlockDevice)place.CreateBlank("MB", 1));
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data.ToArray(), [], image.FormatByte));
        for (int second = 0; second < 60 && place.LastBlock is null; second++)
        {
            machine.Run(MacintoshMachine.ClocksPerSecond);
        }

        // The volume's header, which isn't there.
        place.LastBlock.Should().Be(2);
    }

    // A 512K with a disk of 16 blocks, each with bytes of its own.
    private static (MacDrives Drives, MemoryBlockDevice Disk, byte[] Data) Connect()
    {
        MacDrives drives = new MacBus(MacModel.Mac512K, new byte[MacModel.Mac512K.RomSize]).Drives;
        byte[] data = new byte[16 * 512];
        new Random(135).NextBytes(data);
        MemoryBlockDevice disk = new([.. data], isReadOnly: false);
        drives.HardDisks[0].Insert(disk);
        return (drives, disk, data);
    }
}
