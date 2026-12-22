// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips.Scsi;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="ScsiHardDisk"/> and its <see cref="ScsiTarget"/>, through an <see cref="Ncr5380"/>, against ANSI
///  X3.131-1986 and the ST225N's manual.
/// </summary>
[TestClass]
public sealed class ScsiHardDiskTests
{
    private const int Id = 3;
    private const byte Good = 0x00;
    private const byte CheckCondition = 0x02;
    private const byte Intermediate = 0x10;

    /// <summary>
    ///  The disk answers its own ID, and asks for a command.
    /// </summary>
    [TestMethod]
    public void OnlyItsOwnIdSelectsIt()
    {
        (ScsiHost host, ScsiHardDisk disk, _) = Create();
        Assert.IsFalse(host.Select(Id - 1));
        Assert.IsTrue(host.IsFree);
        Assert.IsTrue(host.Select(Id));
        Assert.IsTrue(disk.IsConnected);
        Assert.AreEqual(ScsiHost.Command, host.Phase);
    }

    /// <summary>
    ///  More than two IDs select nothing, and one without the initiator's does.
    /// </summary>
    [TestMethod]
    public void ThreeIdsAreNotASelection()
    {
        (ScsiHost host, _, _) = Create();
        host.Chip.Write(0, 0x80 | (1 << Id) | 1);
        host.Chip.Write(1, 0x05);
        Assert.AreEqual(ScsiSignals.Select, host.Bus.Signals);

        // One is: the standard lets a lone initiator leave out its own.
        host.Chip.Write(0, 1 << Id);
        Assert.AreEqual(ScsiSignals.Select | ScsiSignals.Busy, host.Bus.Signals);
    }

    /// <summary>
    ///  A disk that isn't there leaves the selection to time out.
    /// </summary>
    [TestMethod]
    public void ADiskWithNoBlocksDoesNotAnswer()
    {
        (ScsiHost host, ScsiHardDisk disk, _) = Create();
        disk.Blocks = null;
        Assert.IsFalse(host.Select(Id));
    }

    /// <summary>
    ///  The first command after a reset succeeds, without the Unit Attention a Macintosh Plus can't take.
    /// </summary>
    [TestMethod]
    public void ItIsReadyAtOnceAfterAReset()
    {
        (ScsiHost host, _, _) = Create();
        host.Chip.Write(1, 0x80);
        host.Chip.Write(1, 0);
        Assert.AreEqual(Good, host.Run(Id, 0, 0, 0, 0, 0, 0).Status);
    }

    /// <summary>
    ///  RST frees the bus in the middle of a command.
    /// </summary>
    [TestMethod]
    public void AResetEndsACommand()
    {
        (ScsiHost host, ScsiHardDisk disk, _) = Create();
        Assert.IsTrue(host.Select(Id));
        host.Send(ScsiHost.Command, 0x08, 0, 0, 0, 1, 0);
        Assert.AreEqual(ScsiHost.DataIn, host.Phase);
        host.Chip.Write(1, 0x80);
        Assert.IsFalse(disk.IsConnected);
        host.Chip.Write(1, 0);
        Assert.IsTrue(host.IsFree);
    }

    /// <summary>
    ///  The six- and ten-byte reads give the blocks they address.
    /// </summary>
    [TestMethod]
    public void BothReadsReadTheirBlocks()
    {
        (ScsiHost host, _, MemoryBlockDevice blocks) = Create();
        (byte[] data, byte status) = host.Run(Id, 0x08, 0, 1, 0x02, 3, 0);
        Assert.AreEqual(Good, status);
        CollectionAssert.AreEqual(Blocks(blocks, 0x102, 3), data);

        (data, status) = host.Run(Id, 0x28, 0, 0, 0, 1, 0x02, 0, 0, 2, 0);
        Assert.AreEqual(Good, status);
        CollectionAssert.AreEqual(Blocks(blocks, 0x102, 2), data);

        // A length of 0 is 256 blocks in six bytes, and none in ten.
        (data, status) = host.Run(Id, 0x08, 0, 0, 1, 0, 0);
        Assert.AreEqual(Good, status);
        CollectionAssert.AreEqual(Blocks(blocks, 1, 256), data);
        (data, status) = host.Run(Id, 0x28, 0, 0, 0, 0, 1, 0, 0, 0, 0);
        Assert.AreEqual(Good, status);
        Assert.IsEmpty(data);
    }

    /// <summary>
    ///  The six- and ten-byte writes change the blocks they address and no others.
    /// </summary>
    [TestMethod]
    public void BothWritesWriteTheirBlocks()
    {
        (ScsiHost host, _, MemoryBlockDevice blocks) = Create();
        byte[] before = Blocks(blocks, 0, (int)blocks.BlockCount);
        byte[] data = [.. Enumerable.Range(0, 1024).Select(i => (byte)(i ^ (i >> 8) ^ 0x5A))];
        Assert.AreEqual(Good, host.RunWith(Id, [0x0A, 0, 0, 4, 2, 0], data));
        Assert.AreEqual(Good, host.RunWith(Id, [0x2A, 0, 0, 0, 1, 1, 0, 0, 2, 0], data));
        data.CopyTo(before, 4 * 512);
        data.CopyTo(before, 0x101 * 512);
        CollectionAssert.AreEqual(before, Blocks(blocks, 0, (int)blocks.BlockCount));
    }

    /// <summary>
    ///  Each block that moves is told of, with whether it was written.
    /// </summary>
    [TestMethod]
    public void EachBlockMovedIsToldOf()
    {
        List<(uint Block, bool IsWrite)> moved = [];
        ScsiHost host = new();
        host.Bus.Add(new ScsiHardDisk(Id, new MemoryBlockDevice(new byte[16 * 512], isReadOnly: false))
        {
            BlockMoved = (block, isWrite) => moved.Add((block, isWrite))
        });

        Assert.AreEqual(Good, host.RunWith(Id, [0x0A, 0, 0, 4, 2, 0], new byte[1024]));
        Assert.AreEqual(Good, host.Run(Id, 0x08, 0, 0, 9, 2, 0).Status);
        CollectionAssert.AreEqual(new[] { (4u, true), (5u, true), (9u, false), (10u, false) }, moved);
    }

    /// <summary>
    ///  A transfer past the end moves nothing, and its sense has the first address that isn't there.
    /// </summary>
    [TestMethod]
    public void ABlockPastTheEndIsAnError()
    {
        (ScsiHost host, _, MemoryBlockDevice blocks) = Create();
        byte[] before = Blocks(blocks, 0, (int)blocks.BlockCount);

        // The last block and the one after it: the sense has the latter's address.
        (byte[] data, byte status) = host.Run(Id, 0x08, 0, 1, 0x3F, 2, 0);
        Assert.AreEqual(CheckCondition, status);
        Assert.IsEmpty(data);
        byte[] sense = host.Run(Id, 0x03, 0, 0, 0, 0xFF, 0).Data;
        Assert.HasCount(22, sense);
        CollectionAssert.AreEqual(new byte[] { 0xF0, 0, 5, 0, 0, 1, 0x40, 14 }, sense[..8]);
        Assert.AreEqual(0x24, sense[12]);

        // Cylinder 4, head 2, sector 14 of 4 heads and 17 sectors.
        CollectionAssert.AreEqual(new byte[] { 0, 4, 2, 14 }, sense[18..]);

        Assert.AreEqual(CheckCondition, host.Run(Id, 0x2A, 0, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 2, 0).Status);
        Assert.AreEqual(CheckCondition, host.Run(Id, 0x0B, 0, 1, 0x40, 0, 0).Status);
        Assert.AreEqual(Good, host.Run(Id, 0x0B, 0, 1, 0x3F, 0, 0).Status);
        CollectionAssert.AreEqual(before, Blocks(blocks, 0, (int)blocks.BlockCount));
    }

    /// <summary>
    ///  The sense lasts until it is read or another command comes, in either of its formats.
    /// </summary>
    [TestMethod]
    public void SenseIsForgottenByTheNextCommand()
    {
        (ScsiHost host, _, _) = Create();
        Assert.AreEqual(CheckCondition, host.Run(Id, 0x02, 0, 0, 0, 0, 0).Status);
        (byte[] sense, byte status) = host.Run(Id, 0x03, 0, 0, 0, 0, 0);
        Assert.AreEqual(Good, status);
        CollectionAssert.AreEqual(new byte[] { 0x20, 0, 0, 0 }, sense);
        CollectionAssert.AreEqual(new byte[4], host.Run(Id, 0x03, 0, 0, 0, 0, 0).Data);

        Assert.AreEqual(CheckCondition, host.Run(Id, 0x02, 0, 0, 0, 0, 0).Status);
        Assert.AreEqual(Good, host.Run(Id, 0, 0, 0, 0, 0, 0).Status);
        sense = host.Run(Id, 0x03, 0, 0, 0, 13, 0).Data;
        CollectionAssert.AreEqual(new byte[] { 0x70, 0, 0, 0, 0, 0, 0, 14, 0, 0, 0, 0, 0 }, sense);
    }

    /// <summary>
    ///  A write-protected disk reads, and refuses to write and format.
    /// </summary>
    [TestMethod]
    public void AProtectedDiskRefusesWrites()
    {
        (ScsiHost host, _, _) = Create(isReadOnly: true);
        Assert.AreEqual(CheckCondition, host.Run(Id, 0x0A, 0, 0, 0, 1, 0).Status);
        Assert.AreEqual(7, host.Run(Id, 0x03, 0, 0, 0, 22, 0).Data[2]);
        Assert.AreEqual(CheckCondition, host.Run(Id, 0x04, 0, 0, 0, 0, 0).Status);
        Assert.AreEqual(0x80, host.Run(Id, 0x1A, 0, 0, 0, 4, 0).Data[2]);
        Assert.AreEqual(Good, host.Run(Id, 0x08, 0, 0, 0, 1, 0).Status);
    }

    /// <summary>
    ///  Inquiry describes the drive, and says that it has one unit.
    /// </summary>
    [TestMethod]
    public void ItSaysWhatItIs()
    {
        (ScsiHost host, _, _) = Create();
        byte[] inquiry = host.Run(Id, 0x12, 0, 0, 0, 0xFF, 0).Data;
        CollectionAssert.AreEqual(new byte[] { 0, 0, 1, 0, 31, 0, 0, 0 }, inquiry[..8]);
        Assert.AreEqual(" SEAGATE          ST225N000\0", System.Text.Encoding.ASCII.GetString(inquiry[8..]));

        // Truncated to what the initiator allows; and there is one unit.
        Assert.HasCount(5, host.Run(Id, 0x12, 0, 0, 0, 5, 0).Data);
        Assert.AreEqual(0x7F, host.Run(Id, 0x12, 0x20, 0, 0, 5, 0).Data[0]);
        Assert.AreEqual(CheckCondition, host.Run(Id, 0, 0x20, 0, 0, 0, 0).Status);
        Assert.AreEqual(0x25, host.Run(Id, 0x03, 0x20, 0, 0, 22, 0).Data[12]);
    }

    /// <summary>
    ///  Read Capacity gives the last block of the disk or of a cylinder.
    /// </summary>
    [TestMethod]
    public void ItGivesItsCapacity()
    {
        (ScsiHost host, _, _) = Create();
        byte[] whole = host.Run(Id, 0x25, 0, 0, 0, 0, 0, 0, 0, 0, 0).Data;
        CollectionAssert.AreEqual(new byte[] { 0, 0, 1, 0x3F, 0, 0, 2, 0 }, whole);

        // The end of the cylinder of 68 blocks that block 70 is in.
        byte[] cylinder = host.Run(Id, 0x25, 0, 0, 0, 0, 70, 0, 0, 1, 0).Data;
        CollectionAssert.AreEqual(new byte[] { 0, 0, 0, 135, 0, 0, 2, 0 }, cylinder);
    }

    /// <summary>
    ///  Mode Sense gives the block descriptor and the pages asked for.
    /// </summary>
    [TestMethod]
    public void ItsModePagesHaveItsGeometry()
    {
        (ScsiHost host, _, _) = Create();
        byte[] all = host.Run(Id, 0x1A, 0, 0x3F, 0, 0xFF, 0).Data;
        Assert.AreEqual(all.Length - 1, all[0]);
        CollectionAssert.AreEqual(new byte[] { 0, 0, 8, 0, 0, 1, 0x40, 0, 0, 2, 0 }, all[1..12]);

        byte[] format = host.Run(Id, 0x1A, 0, 0x03, 0, 0xFF, 0).Data;
        CollectionAssert.AreEqual(new byte[] { 3, 22 }, format[12..14]);
        CollectionAssert.AreEqual(new byte[] { 17, 2, 0, 0, 1 }, format[23..28]);

        // 320 blocks fill five cylinders of four heads.
        byte[] geometry = host.Run(Id, 0x1A, 0, 0x04, 0, 0xFF, 0).Data;
        CollectionAssert.AreEqual(new byte[] { 4, 16, 0, 0, 5, 4 }, geometry[12..18]);

        // Of the changeable values there are only the operating parameters, and none.
        byte[] changeable = host.Run(Id, 0x1A, 0, 0x3E, 0, 0xFF, 0).Data;
        CollectionAssert.AreEqual(new byte[] { 0, 2, 0, 0 }, changeable[12..]);
    }

    /// <summary>
    ///  Mode Select refuses a block length other than 512.
    /// </summary>
    [TestMethod]
    public void ModeSelectTakesOnlyItsBlockLength()
    {
        (ScsiHost host, _, _) = Create();
        byte[] command = [0x15, 0, 0, 0, 12, 0];
        Assert.AreEqual(Good, host.RunWith(Id, command, [0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 2, 0]));
        Assert.AreEqual(CheckCondition, host.RunWith(Id, command, [0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 4, 0]));
        Assert.AreEqual(Good, host.Run(Id, 0x15, 0, 0, 0, 0, 0).Status);
    }

    /// <summary>
    ///  A list that a reset cuts short asks nothing of the next command.
    /// </summary>
    [TestMethod]
    public void AResetForgetsAParameterList()
    {
        (ScsiHost host, _, _) = Create();
        Assert.IsTrue(host.Select(Id));
        host.Send(ScsiHost.Command, 0x1D, 0, 0, 2, 88, 0);
        host.Send(ScsiHost.DataOut, new byte[10]);
        host.Chip.Write(1, 0x80);
        host.Chip.Write(1, 0);
        Assert.AreEqual(Good, host.Run(Id, 0x12, 0, 0, 0, 36, 0).Status);
        Assert.AreEqual(Good, host.RunWith(Id, [0x1D, 0, 0, 2, 88, 0], new byte[600]));
    }

    /// <summary>
    ///  Reserve has a list only with its extent bit, whatever its length says.
    /// </summary>
    [TestMethod]
    public void ReserveTakesOnlyExtents()
    {
        (ScsiHost host, _, _) = Create();
        Assert.AreEqual(Good, host.Run(Id, 0x16, 0, 0, 0, 8, 0).Status);
        Assert.AreEqual(Good, host.RunWith(Id, [0x16, 1, 0, 0, 8, 0], new byte[8]));
        Assert.AreEqual(Good, host.Run(Id, 0x17, 0, 0, 0, 8, 0).Status);
    }

    /// <summary>
    ///  A relative address is refused, not taken for a block's own.
    /// </summary>
    [TestMethod]
    public void ARelativeAddressIsRefused()
    {
        (ScsiHost host, _, _) = Create();
        foreach (byte operation in (byte[])[0x25, 0x28, 0x2A])
        {
            Assert.AreEqual(CheckCondition, host.Run(Id, operation, 1, 0, 0, 0, 1, 0, 0, 1, 0).Status);
        }
    }

    /// <summary>
    ///  A disk that is protected between a write's command and its data ends the command with an error.
    /// </summary>
    [TestMethod]
    public void ProtectingTheDiskEndsAWrite()
    {
        (ScsiHost host, _, MemoryBlockDevice blocks) = Create();
        byte[] before = Blocks(blocks, 0, 2);
        Assert.IsTrue(host.Select(Id));
        host.Send(ScsiHost.Command, 0x0A, 0, 0, 0, 2, 0);
        blocks.IsWriteProtected = true;
        host.Send(ScsiHost.DataOut, new byte[512]);
        Assert.AreEqual((CheckCondition, 0), host.Finish());
        CollectionAssert.AreEqual(before, Blocks(blocks, 0, 2));
    }

    /// <summary>
    ///  A command whose disk goes away, or gives way to a smaller one, ends with the drive not ready.
    /// </summary>
    /// <param name="operation">The command: a read, a write or a format with a defect list.</param>
    /// <param name="blockCount">The blocks of the new disk, or 0 for none.</param>
    [TestMethod]
    [DataRow(0x08, 0)]
    [DataRow(0x08, 1)]
    [DataRow(0x0A, 0)]
    [DataRow(0x0A, 1)]
    [DataRow(0x04, 0)]
    public void ChangingTheDiskEndsACommand(int operation, int blockCount)
    {
        (ScsiHost host, ScsiHardDisk disk, _) = Create();
        Assert.IsTrue(host.Select(Id));
        bool isFormat = operation == 0x04;
        host.Send(ScsiHost.Command, (byte)operation, (byte)(isFormat ? 0x10 : 0), 0, (byte)(isFormat ? 0 : 1), 2, 0);
        disk.Blocks = blockCount == 0
            ? null
            : new MemoryBlockDevice(new byte[blockCount * 512], isReadOnly: false);

        if (operation == 0x08) { Assert.HasCount(512, host.Receive(ScsiHost.DataIn)); }
        else { host.Send(ScsiHost.DataOut, new byte[isFormat ? 4 : 512]); }
        Assert.AreEqual((CheckCondition, 0), host.Finish());

        disk.Blocks = new MemoryBlockDevice(new byte[512], isReadOnly: false);
        byte[] sense = host.Run(Id, 0x03, 0, 0, 0, 22, 0).Data;
        Assert.AreEqual((2, 4), (sense[2], sense[12]));
    }

    /// <summary>
    ///  ATN with a command's last message has the target take a message before it lets go of the bus.
    /// </summary>
    [TestMethod]
    public void TheLastMessageCanBeAnswered()
    {
        (ScsiHost host, _, _) = Create();
        Assert.IsTrue(host.Select(Id));
        host.Send(ScsiHost.Command, 0, 0, 0, 0, 0, 0);
        Assert.HasCount(1, host.Receive(ScsiHost.Status));
        Assert.HasCount(1, host.Receive(ScsiHost.MessageIn, limit: 1, attention: true));
        host.Send(ScsiHost.MessageOut, 0x07);
        Assert.IsTrue(host.IsFree);
    }

    /// <summary>
    ///  A format erases the disk after its defect list, and Reassign Blocks takes a list and erases nothing.
    /// </summary>
    [TestMethod]
    public void FormattingErasesAndTakesDefects()
    {
        (ScsiHost host, _, MemoryBlockDevice blocks) = Create();
        Assert.AreEqual(Good, host.RunWith(Id, [0x07, 0, 0, 0, 0, 0], [0, 0, 0, 4, 0, 0, 0, 9]));
        Assert.IsTrue(Blocks(blocks, 9, 1).Any(value => value != 0));

        // A list with two defects, and then one with none.
        Assert.AreEqual(Good, host.RunWith(Id, [0x04, 0x10, 0, 0, 1, 0], [0, 0, 0, 8, 0, 0, 0, 1, 0, 0, 0, 2]));
        Assert.IsTrue(Blocks(blocks, 0, (int)blocks.BlockCount).All(value => value == 0));
        Fill(blocks);
        Assert.AreEqual(Good, host.RunWith(Id, [0x04, 0x18, 0, 0, 1, 0], [0, 0, 0, 0]));
        Assert.IsTrue(Blocks(blocks, 0, (int)blocks.BlockCount).All(value => value == 0));
        Fill(blocks);
        Assert.AreEqual(Good, host.Run(Id, 0x04, 0, 0, 0, 1, 0).Status);
        Assert.IsTrue(Blocks(blocks, 0, (int)blocks.BlockCount).All(value => value == 0));
    }

    /// <summary>
    ///  The Identify message's unit goes before the command's, for its connection.
    /// </summary>
    [TestMethod]
    public void IdentifyGivesTheUnit()
    {
        (ScsiHost host, _, _) = Create();
        Assert.IsTrue(host.Select(Id, attention: true));
        host.Send(ScsiHost.MessageOut, 0xC1);
        host.Send(ScsiHost.Command, 0, 0, 0, 0, 0, 0);
        Assert.AreEqual((CheckCondition, 0), host.Finish());

        // A later command's own unit is what counts without one.
        Assert.AreEqual(Good, host.Run(Id, 0, 0, 0, 0, 0, 0).Status);
    }

    /// <summary>
    ///  A message the disk doesn't know is rejected, and the command follows.
    /// </summary>
    [TestMethod]
    public void AnUnknownMessageIsRejected()
    {
        (ScsiHost host, _, _) = Create();
        Assert.IsTrue(host.Select(Id, attention: true));
        host.Send(ScsiHost.MessageOut, 0x80, 0x55);
        CollectionAssert.AreEqual(new byte[] { 0x07 }, host.Receive(ScsiHost.MessageIn));
        host.Send(ScsiHost.Command, 0, 0, 0, 0, 0, 0);
        Assert.AreEqual((Good, 0), host.Finish());
    }

    /// <summary>
    ///  Abort and Bus Device Reset let go of the bus in the middle of a command's data.
    /// </summary>
    /// <param name="message">The message.</param>
    [TestMethod]
    [DataRow((byte)0x06)]
    [DataRow((byte)0x0C)]
    public void AbortAndResetMessagesFreeTheBusInACommand(byte message)
    {
        (ScsiHost host, ScsiHardDisk disk, _) = Create();
        Assert.IsTrue(host.Select(Id));
        host.Send(ScsiHost.Command, 0x08, 0, 0, 0, 1, 0);
        Assert.HasCount(10, host.Receive(ScsiHost.DataIn, limit: 10));

        // ATN has the target ask for a message after the byte in progress.
        Assert.HasCount(1, host.Receive(ScsiHost.DataIn, limit: 1, attention: true));
        host.Send(ScsiHost.MessageOut, message);
        Assert.IsTrue(host.IsFree);
        Assert.IsFalse(disk.IsConnected);
    }

    /// <summary>
    ///  A message in the middle of the data loses none of it.
    /// </summary>
    [TestMethod]
    public void ACommandGoesOnAfterAMessage()
    {
        (ScsiHost host, _, MemoryBlockDevice blocks) = Create();
        Assert.IsTrue(host.Select(Id));
        host.Send(ScsiHost.Command, 0x08, 0, 0, 0, 1, 0);
        byte[] first = host.Receive(ScsiHost.DataIn, limit: 10, attention: true);
        host.Send(ScsiHost.MessageOut, 0x08);
        byte[] rest = host.Receive(ScsiHost.DataIn);
        CollectionAssert.AreEqual(Blocks(blocks, 0, 1), (byte[])[.. first, .. rest]);
        Assert.AreEqual((Good, 0), host.Finish());
    }

    /// <summary>
    ///  A linked command that succeeds is followed by the next on the same connection.
    /// </summary>
    [TestMethod]
    public void LinkedCommandsKeepTheBus()
    {
        (ScsiHost host, _, MemoryBlockDevice blocks) = Create();
        Assert.IsTrue(host.Select(Id));
        host.Send(ScsiHost.Command, 0x08, 0, 0, 5, 1, 0x01);
        CollectionAssert.AreEqual(Blocks(blocks, 5, 1), host.Receive(ScsiHost.DataIn));
        Assert.AreEqual((Intermediate, 0x0A), host.Finish());

        host.Send(ScsiHost.Command, 0, 0, 0, 0, 0, 0x03);
        Assert.AreEqual((Intermediate, 0x0B), host.Finish());

        // An error breaks the chain.
        host.Send(ScsiHost.Command, 0x02, 0, 0, 0, 0, 0x01);
        Assert.AreEqual((CheckCondition, 0), host.Finish());
        Assert.IsTrue(host.IsFree);
    }

    private static (ScsiHost Host, ScsiHardDisk Disk, MemoryBlockDevice Blocks) Create(bool isReadOnly = false)
    {
        MemoryBlockDevice blocks = new(new byte[512 * 320], isReadOnly);
        if (!isReadOnly) { Fill(blocks); }
        ScsiHost host = new();
        ScsiHardDisk disk = new(Id, blocks);
        host.Bus.Add(disk);
        return (host, disk, blocks);
    }

    private static void Fill(MemoryBlockDevice blocks)
    {
        byte[] data = new byte[512];
        for (uint block = 0; block < blocks.BlockCount; block++)
        {
            for (int i = 0; i < data.Length; i++) { data[i] = (byte)((i * 7) + (block * 13) + (block >> 8) + 1); }
            blocks.WriteBlock(block, data);
        }
    }

    private static byte[] Blocks(MemoryBlockDevice blocks, uint first, int count)
    {
        byte[] data = new byte[count * 512];
        for (int i = 0; i < count; i++) { blocks.ReadBlock(first + (uint)i, data.AsSpan(i * 512, 512)); }
        return data;
    }
}
