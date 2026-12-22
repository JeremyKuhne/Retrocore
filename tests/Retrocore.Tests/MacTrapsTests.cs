// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's trap words as their macros.
/// </summary>
[TestClass]
public class MacTrapsTests
{
    /// <summary>
    ///  Trap words read as <em>Inside Macintosh</em>'s macros, with the flags their bits give.
    /// </summary>
    /// <param name="word">The word.</param>
    /// <param name="macro">The macro, or null for none.</param>
    [TestMethod]
    [DataRow(0xA970, "_GetNextEvent")]
    [DataRow(0xAD70, "_GetNextEvent ,AUTOPOP")]
    [DataRow(0xA850, "_InitCursor")]
    [DataRow(0xA9FE, "_PutScrap")]
    [DataRow(0xA8DE, "_SetRecRgn")]
    [DataRow(0xA8DF, "_RectRgn")]
    [DataRow(0xA9EB, "_FP68K")]
    [DataRow(0xA815, "_SCSIDispatch")]
    [DataRow(0xA000, "_Open")]
    [DataRow(0xA200, "_HOpen")]
    [DataRow(0xA607, "_HGetVInfo ,ASYNC")]
    [DataRow(0xA614, "_HGetVol ,ASYNC")]
    [DataRow(0xA215, "_HSetVol")]
    [DataRow(0xA041, "_SetFilLock")]
    [DataRow(0xA241, "_HSetFLock")]
    [DataRow(0xA242, "_HRstFLock")]
    [DataRow(0xA210, "_AllocContig")]
    [DataRow(0xA002, "_Read")]
    [DataRow(0xA402, "_Read ,ASYNC")]
    [DataRow(0xA203, "_Write ,IMMED")]
    [DataRow(0xA260, "_HFSDispatch")]
    [DataRow(0xA122, "_NewHandle")]
    [DataRow(0xA722, "_NewHandle ,SYS,CLEAR")]
    [DataRow(0xA31E, "_NewPtr ,CLEAR")]
    [DataRow(0xA02E, "_BlockMove")]
    [DataRow(0xA02F, "_PostEvent")]
    [DataRow(0xA12F, "_PPostEvent")]
    [DataRow(0xA63C, "_CmpString ,MARKS,CASE")]
    [DataRow(0xA146, "_GetTrapAddress")]
    [DataRow(0xA346, "_GetTrapAddress ,NEWOS")]
    [DataRow(0xA746, "_GetTrapAddress ,NEWTOOL")]
    [DataRow(0xA054, "_UprString")]
    [DataRow(0xA254, "_UprString ,MARKS")]
    [DataRow(0xA06A, "_HSetState")]
    [DataRow(0xA077, "_CountADBs")]
    [DataRow(0xA07C, "_ADBOp")]
    [DataRow(0xA075, "_SIntInstall")]
    [DataRow(0xA082, "_DTInstall")]
    [DataRow(0xA090, "_SysEnvirons")]
    [DataRow(0xA9C3, "_KeyTrans")]
    [DataRow(0xA87D, "_ClosePort")]
    [DataRow(0xAA45, "_NewCWindow")]
    [DataRow(0xAE45, "_NewCWindow ,AUTOPOP")]
    [DataRow(0xAAA0, "_Palette2CTab")]
    [DataRow(0xAB70, null)]
    [DataRow(0xA037, null)]
    [DataRow(0xA0FF, null)]
    [DataRow(0xA9FF, null)]
    [DataRow(0x9FFF, null)]
    [DataRow(0xB000, null)]
    public void TrapWordsReadAsTheirMacros(int word, string? macro) => MacTraps.Name((ushort)word).Should().Be(macro);

    /// <summary>
    ///  A breakpoint finds a call by its name or by any word that makes it, and stops at its words with any flags.
    /// </summary>
    /// <param name="text">The call as a breakpoint names it.</param>
    /// <param name="word">A trap word.</param>
    /// <param name="same">Whether the breakpoint stops there.</param>
    [TestMethod]
    [DataRow("GetNextEvent", 0xA970, true)]
    [DataRow("_getnextevent", 0xAD70, true)]
    [DataRow("$A970", 0xAD70, true)]
    [DataRow("GetNextEvent", 0xA971, false)]
    [DataRow("NewHandle", 0xA122, true)]
    [DataRow("$A122", 0xA722, true)]
    [DataRow("Open", 0xA400, true)]
    [DataRow("Open", 0xA200, false)]
    [DataRow("HOpen", 0xA600, true)]
    [DataRow("PostEvent", 0xA02F, true)]
    [DataRow("PostEvent", 0xA12F, false)]
    [DataRow("PPostEvent", 0xA12F, true)]
    [DataRow("$A0FF", 0xA1FF, true)]
    [DataRow("CloseCPort", 0xA87D, true)]
    [DataRow("ClosePort", 0xA87D, true)]
    [DataRow("_Pack4", 0xA9EB, true)]
    [DataRow("Elems68K", 0xA9EC, true)]
    [DataRow("Pack5", 0xA9EC, true)]
    public void CallsAreFoundWithAnyFlags(string text, int word, bool same)
    {
        int call = MacTraps.Set.Parse(text) ?? 0;
        call.Should().NotBe(0, "the text names a call");
        MacTraps.Set.Same(call, word).Should().Be(same);
    }

    /// <summary>
    ///  A name that no trap has, and a number that isn't a trap word, find none.
    /// </summary>
    /// <param name="text">The text.</param>
    [TestMethod]
    [DataRow("Nothing")]
    [DataRow("$9FFF")]
    [DataRow("$B000")]
    [DataRow("$1A970")]
    public void OtherWordsAreNoCalls(string text) => MacTraps.Set.Parse(text).Should().BeNull();

    /// <summary>
    ///  A log message's call has its parameters from the registers, the parameter block and the stack.
    /// </summary>
    /// <param name="word">The trap word.</param>
    /// <param name="description">The description.</param>
    [TestMethod]
    [DataRow(0xA000, "Open \"Boot\"")]
    [DataRow(0xA20B, "HRename \"Boot\" to \"B?\"")]
    [DataRow(0xA00D, "SetFileInfo \"Boot\"")]
    [DataRow(0xA80C, "RGetResource 'CODE' 1")]
    [DataRow(0xA002, "Read ref -5, 512 bytes")]
    [DataRow(0xA403, "Write ref -5, 512 bytes")]
    [DataRow(0xA004, "Control ref -5, code 72")]
    [DataRow(0xA001, "Close ref -5")]
    [DataRow(0xA722, "NewHandle 300 bytes")]
    [DataRow(0xA9A0, "GetResource 'CODE' 1")]
    [DataRow(0xADA0, "GetResource ' 12?' 17477")]
    [DataRow(0xA9F0, "LoadSeg 1")]
    [DataRow(0xA975, "TickCount")]
    [DataRow(0xA0FF, "$A0FF")]
    public void CallsAreDescribedWithTheirParameters(int word, string description)
    {
        byte[] memory = new byte[0x400];
        "\u0004Boot"u8.CopyTo(memory.AsSpan(0x200));
        ((ReadOnlySpan<byte>)[2, (byte)'B', 0x8E]).CopyTo(memory.AsSpan(0x210));
        BinaryPrimitives.WriteUInt32BigEndian(memory.AsSpan(0x100 + 18), 0x200);
        BinaryPrimitives.WriteInt16BigEndian(memory.AsSpan(0x100 + 24), -5);
        BinaryPrimitives.WriteInt16BigEndian(memory.AsSpan(0x100 + 26), 72);
        BinaryPrimitives.WriteUInt32BigEndian(memory.AsSpan(0x100 + 28), 0x210);
        BinaryPrimitives.WriteUInt32BigEndian(memory.AsSpan(0x100 + 36), 512);

        // The number of GetResource, then its type. With AUTOPOP they are under a return address.
        "\0\u0001CODE 12"u8.CopyTo(memory.AsSpan(0x300));
        MacTraps.Describe(new(MacTraps.Set, word), a0: 0x100, d0: 300, stack: 0x300, address => memory[address])
            .Should().Be(description);
    }

    /// <summary>
    ///  With a positive index, GetFileInfo finds a file by its place in the directory: it writes the name, which is
    ///  still another file's when it is called.
    /// </summary>
    /// <param name="index">The index.</param>
    /// <param name="description">The description.</param>
    [TestMethod]
    [DataRow(3, "HGetFileInfo entry 3")]
    [DataRow(0, "HGetFileInfo \"Boot\"")]
    [DataRow(-1, "HGetFileInfo \"Boot\"")]
    public void FilesAreFoundByNameOrIndex(int index, string description)
    {
        byte[] memory = new byte[0x400];
        "\u0004Boot"u8.CopyTo(memory.AsSpan(0x200));
        BinaryPrimitives.WriteUInt32BigEndian(memory.AsSpan(0x100 + 18), 0x200);
        BinaryPrimitives.WriteInt16BigEndian(memory.AsSpan(0x100 + 28), (short)index);
        MacTraps.Describe(new(MacTraps.Set, 0xA20C), a0: 0x100, d0: 0, stack: 0x300, address => memory[address])
            .Should().Be(description);
    }
}
