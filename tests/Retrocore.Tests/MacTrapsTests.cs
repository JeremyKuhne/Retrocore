// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
    [DataRow(0xA037, null)]
    [DataRow(0xA0FF, null)]
    [DataRow(0xA9FF, null)]
    [DataRow(0x9FFF, null)]
    [DataRow(0xB000, null)]
    public void TrapWordsReadAsTheirMacros(int word, string? macro) => MacTraps.Name((ushort)word).Should().Be(macro);
}
