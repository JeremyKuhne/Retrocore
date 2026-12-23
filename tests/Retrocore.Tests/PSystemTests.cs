// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Pascal;

namespace Retrocore.Tests;

/// <summary>
///  The p-code of the UCSD p-System's version IV.0 (<see cref="PSystemPcode"/>) and its stack
///  (<see cref="PSystemMachine"/>), on memory laid out as the p-System's Internal Architecture guide says.
/// </summary>
[TestClass]
public class PSystemTests
{
    // Two segments, FIRST at $1000 in bank 0 and SECOND at $2000 in bank 2, and their environment records.
    private const ushort First = 0x1000;
    private const ushort Second = 0x2000;
    private const ushort FirstRecord = 0x0100;
    private const ushort SecondRecord = 0x0200;

    /// <summary>
    ///  Each kind of parameter reads as the guide's formats say, and a jump goes from the p-code after it.
    /// </summary>
    /// <param name="code">The p-code's bytes.</param>
    /// <param name="text">What it decodes to.</param>
    /// <param name="length">Its length in bytes.</param>
    [TestMethod]
    [DataRow(new byte[] { 0x05 }, "SLDC 5", 1)]
    [DataRow(new byte[] { 0x2F }, "SLDL16", 1)]
    [DataRow(new byte[] { 0x7F }, "SIND7", 1)]
    [DataRow(new byte[] { 0x80, 0xFF }, "LDCB 255", 2)]
    [DataRow(new byte[] { 0x81, 0xFE, 0xFF }, "LDCI -2", 3)]
    [DataRow(new byte[] { 0x87, 0x7F }, "LDL 127", 2)]
    [DataRow(new byte[] { 0x87, 0x81, 0x02 }, "LDL 258", 3)]
    [DataRow(new byte[] { 0x89, 0x01, 0x80, 0x80 }, "LOD 1, 128", 4)]
    [DataRow(new byte[] { 0x83, 0x02, 0x05, 0x07 }, "LDC 2, 5, 7", 4)]
    [DataRow(new byte[] { 0x95, 0x01, 0x02, 0x03 }, "CXI 1, 2, 3", 4)]
    [DataRow(new byte[] { 0xF2, 0x81, 0x00 }, "LDCRL 256", 3)]
    [DataRow(new byte[] { 0x97 }, "CFP", 1)]
    [DataRow(new byte[] { 0x8A, 0x04 }, "UJP $0006", 2)]
    [DataRow(new byte[] { 0xD4, 0xFC }, "FJP -$0002", 2)]
    [DataRow(new byte[] { 0x8B, 0x00, 0x01 }, "UJPL $0103", 3)]
    [DataRow(new byte[] { 0xA9, 0x02, 0x00, 0x00 }, "NAT-INFO 2", 4)]
    public void PcodesDecode(byte[] code, string text, int length)
    {
        PSystemInstruction instruction = PSystemPcode.Decode(offset => code[offset], 0)
            ?? throw new AssertFailedException("The p-code did not decode.");

        instruction.ToString().Should().Be(text);
        instruction.Length.Should().Be(length);
    }

    /// <summary>
    ///  Opcodes the guide leaves unused or reserved don't decode.
    /// </summary>
    [TestMethod]
    public void UnusedOpcodesDoNotDecode()
    {
        foreach (byte code in (byte[])[0x40, 0x5F, 0xAA, 0xAF, 0xF5, 0xFF])
        {
            PSystemPcode.Decode(_ => code, 0).Should().BeNull($"${code:X2} is unused");
        }
    }

    /// <summary>
    ///  The running procedure comes from the registers, and its callers from each mark stack control word, whose IPC
    ///  counts from the start of the caller's segment and whose environment record says where that is.
    /// </summary>
    [TestMethod]
    public void TheStackReadsThroughTheEnvironmentRecords()
    {
        PSystemTestMemory memory = Machine();
        IReadOnlyList<PascalFrame> frames = Reader(memory).Frames(Registers());

        frames.Should().HaveCount(2);
        PascalFrame top = frames[0];
        top.Procedure.Should().Be(2);
        top.Segment.Should().Be(new PascalPointer(Second, 2));
        top.Entry.Address.Should().Be(Second + 0x24);
        top.Offset.Should().Be(1);
        top.Words.Should().Be(5, "RPU drops the three locals and two parameters");
        top.Local(1).Should().Be(new PascalPointer(0x800A, 0));

        PascalFrame caller = frames[1];
        caller.Procedure.Should().Be(1);
        caller.Segment.Should().Be(new PascalPointer(First, 0));
        caller.Offset.Should().Be(2);
        caller.Environment.Should().Be(FirstRecord);
        caller.Mark.Address.Should().Be(0x8100);
    }

    /// <summary>
    ///  A caller whose segment was taken out of memory is still a frame, with its callers, but its procedure's start
    ///  isn't known.
    /// </summary>
    [TestMethod]
    public void ACallersSegmentCanBeOutOfMemory()
    {
        PSystemTestMemory memory = Machine();
        PSystemMachine reader = new(memory, record => record == SecondRecord ? new(Second, 2) : null);
        IReadOnlyList<PascalFrame> frames = reader.Frames(Registers());

        frames.Should().HaveCount(2);
        frames[1].InMemory.Should().BeFalse();
        frames[1].Procedure.Should().Be(1);
        frames[1].Offset.Should().Be(0x12, "it counts from the segment");
        frames[1].Words.Should().Be(0);
    }

    /// <summary>
    ///  A caller whose number is negative goes on at the code that returns, not at the IPC beside it.
    /// </summary>
    [TestMethod]
    public void ACallerWithANegativeNumberIsLeaving()
    {
        PSystemTestMemory memory = Machine();
        memory.Words(0, 0x8008, 0xFFFF);
        IReadOnlyList<PascalFrame> frames = Reader(memory).Frames(Registers());

        frames.Should().HaveCount(2);
        frames[1].Procedure.Should().Be(1);
        frames[1].Offset.Should().Be(3);
    }

    /// <summary>
    ///  A mark stack control word of garbage ends the frames.
    /// </summary>
    [TestMethod]
    public void AGarbageControlWordEndsTheFrames()
    {
        PSystemTestMemory memory = Machine();
        memory.Words(0, 0x8000, 0x8000, 0x8100, 0x8000, 0x8000, 0x8000);
        Reader(memory).Frames(Registers()).Should().ContainSingle();
    }

    /// <summary>
    ///  Registers that name no procedure of the segment, or an IPC outside its code, read no frames.
    /// </summary>
    [TestMethod]
    public void RegistersThatDoNotMakeSenseReadNoFrames()
    {
        PSystemMachine reader = Reader(Machine());
        reader.Frames(Registers() with { Procedure = 3 }).Should().BeEmpty();
        reader.Frames(Registers() with { Procedure = 0 }).Should().BeEmpty();
        reader.Frames(Registers() with { Code = new(Second + 0x100, 2) }).Should().BeEmpty();
        reader.Frames(Registers() with { Code = new(Second + 0x22, 2) }).Should()
            .BeEmpty("the code starts after Data_Size");
    }

    private static PSystemMachine Reader(PSystemTestMemory memory) =>
        new(memory, record => record == SecondRecord ? new PascalPointer(Second, 2) : new PascalPointer(First, 0));

    private static PSystemRegisters Registers() =>
        new(
            SecondRecord,
            Procedure: 2,
            new(Second, 2),
            new(Second + 0x25, 2),
            Mark: new(0x8000, 0),
            Stack: new(0x7FFE, 0),
            Base: new(0x9000, 0));

    // Procedure 2 of SECOND, called from procedure 1 of FIRST, whose own caller is no higher on the stack.
    private static PSystemTestMemory Machine()
    {
        PSystemTestMemory memory = new();

        // FIRST: the dictionary at $20, one procedure, its Data_Size at $0E and its code from $10: three NOPs and RPU 0.
        memory.Words(0, First, 0x0010);
        memory.Words(0, First + 0x0C, 0x0013, 0x0000);
        memory.Bytes(0, First + 0x10, 0x9C, 0x9C, 0x9C, 0x96, 0x00);
        memory.Words(0, First + 0x1E, 0x0007, 0x0001);

        // SECOND: the dictionary at $30, two procedures; the second's Data_Size, three words, at $22: NOP, NOP, RPU 5.
        memory.Words(2, Second, 0x0018);
        memory.Words(2, Second + 0x20, 0x0026, 0x0003);
        memory.Bytes(2, Second + 0x24, 0x9C, 0x9C, 0x96, 0x05);
        memory.Words(2, Second + 0x2C, 0x0011, 0x0008, 0x0002);

        // The mark stack control words: static link, dynamic link, IPC, E_Rec and procedure.
        memory.Words(0, 0x8000, 0x8100, 0x8100, 0x0012, FirstRecord, 0x0001);
        memory.Words(0, 0x8100, 0x8100, 0x8100, 0x0000, 0x0000, 0x0000);
        return memory;
    }
}
