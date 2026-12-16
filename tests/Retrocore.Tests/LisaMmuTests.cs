// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa MMU's translation, against the Lisa Hardware Reference Manual's section 2.3 and MAME's lisammu.cpp.
/// </summary>
[TestClass]
public class LisaMmuTests
{
    /// <summary>
    ///  At reset the MMU is in setup mode: an address with bit 14 clear goes to special I/O as it is, and one with bit
    ///  14 set is translated through context 0, whatever the context latches say.
    /// </summary>
    [TestMethod]
    public void SetupModeBypassesUnlessBitFourteen()
    {
        LisaMmu mmu = new();
        mmu.IsSetup.Should().BeTrue();
        mmu.Translate(0xFE_1234, supervisor: false, write: true, out uint physical).Should().Be(LisaSpace.SpecialIo);
        physical.Should().Be(0xFE_1234u);

        mmu.Translate(0x00_4000, supervisor: true, write: false, out _).Should().Be(LisaSpace.None, "context 0 is invalid");

        Map(mmu, context: 0, segment: 0, origin: 0x010, limit: 0x700);
        Map(mmu, context: 2, segment: 0, origin: 0x020, limit: 0x700);
        mmu.Context = 2;
        mmu.Translate(0x00_4002, supervisor: false, write: true, out physical).Should().Be(LisaSpace.Memory);
        physical.Should().Be(0x2000u + 0x4002u, "setup mode translates through context 0");
    }

    /// <summary>
    ///  Out of setup mode, the page is added to the origin and the byte in the page passes through; supervisor
    ///  accesses use context 0 and user accesses the selected context.
    /// </summary>
    [TestMethod]
    public void TranslatesByContextAndMode()
    {
        LisaMmu mmu = new();
        Map(mmu, context: 0, segment: 3, origin: 0x100, limit: 0x700);
        Map(mmu, context: 1, segment: 3, origin: 0x200, limit: 0x700);
        mmu.IsSetup = false;
        mmu.Context = 1;

        uint logical = (3u << 17) | 0x0_1234;
        mmu.Translate(logical, supervisor: true, write: false, out uint physical).Should().Be(LisaSpace.Memory);
        physical.Should().Be((0x100u << 9) + 0x1234u);
        mmu.Translate(logical, supervisor: false, write: false, out physical).Should().Be(LisaSpace.Memory);
        physical.Should().Be((0x200u << 9) + 0x1234u);
    }

    /// <summary>
    ///  A limit is a page count in two's complement: 0 is all 256 pages, $FF one. A stack segment is used from its
    ///  top down, so its limit is the ones' complement of the lowest page it may use: $FF is all 256 pages and 0
    ///  the top one.
    /// </summary>
    /// <param name="limit">The limit register.</param>
    /// <param name="page">The page within the segment.</param>
    /// <param name="allowed">Whether the access goes through.</param>
    [TestMethod]
    [DataRow(0x700, 0xFF, true)]
    [DataRow(0x7FF, 0x00, true)]
    [DataRow(0x7FF, 0x01, false)]
    [DataRow(0x7F0, 0x0F, true)]
    [DataRow(0x7F0, 0x10, false)]
    [DataRow(0x6FF, 0x00, true)]
    [DataRow(0x600, 0xFF, true)]
    [DataRow(0x600, 0xFE, false)]
    [DataRow(0x6F0, 0x0F, true)]
    [DataRow(0x6F0, 0x0E, false)]
    public void LimitsArePageCounts(int limit, int page, bool allowed)
    {
        LisaMmu mmu = new();
        Map(mmu, context: 0, segment: 1, origin: 0x400, limit: (ushort)limit);
        mmu.IsSetup = false;

        uint logical = (1u << 17) | ((uint)page << 9) | 0x1FE;
        mmu.Translate(logical, supervisor: true, write: true, out _).Should().Be(allowed ? LisaSpace.Memory : LisaSpace.None);
    }

    /// <summary>
    ///  The control bits pick the space and whether the segment can be written; codes the manual leaves undefined are
    ///  invalid.
    /// </summary>
    /// <param name="code">The control bits.</param>
    /// <param name="read">The space a read reaches.</param>
    /// <param name="write">The space a write reaches.</param>
    [TestMethod]
    [DataRow(4, LisaSpace.Memory, LisaSpace.None)]
    [DataRow(5, LisaSpace.Memory, LisaSpace.None)]
    [DataRow(6, LisaSpace.Memory, LisaSpace.Memory)]
    [DataRow(7, LisaSpace.Memory, LisaSpace.Memory)]
    [DataRow(9, LisaSpace.Io, LisaSpace.Io)]
    [DataRow(12, LisaSpace.None, LisaSpace.None)]
    [DataRow(15, LisaSpace.SpecialIo, LisaSpace.SpecialIo)]
    [DataRow(0, LisaSpace.None, LisaSpace.None)]
    [DataRow(8, LisaSpace.None, LisaSpace.None)]
    public void ControlBitsPickTheSpace(int code, LisaSpace read, LisaSpace write)
    {
        LisaMmu mmu = new();

        // A stack's full length is $FF; the others' is 0.
        int pages = code is 4 or 6 ? 0xFF : 0;
        Map(mmu, context: 0, segment: 126, origin: 0, limit: (ushort)((code << 8) | pages));
        mmu.IsSetup = false;

        mmu.Translate(0xFC_E012, supervisor: true, write: false, out _).Should().Be(read);
        mmu.Translate(0xFC_E012, supervisor: true, write: true, out _).Should().Be(write);
    }

    /// <summary>
    ///  The registers hold 12 bits, and each context has its own.
    /// </summary>
    [TestMethod]
    public void RegistersAreTwelveBitsPerContext()
    {
        LisaMmu mmu = new();
        mmu.Context = 3;
        mmu.WriteOrigin(127, 0xF123);
        mmu.WriteLimit(127, 0xFF0F);
        mmu.ReadOrigin(127).Should().Be(0x123);
        mmu.ReadLimit(127).Should().Be(0xF0F);

        mmu.Context = 0;
        mmu.ReadOrigin(127).Should().Be(0);
        Action wrong = () => mmu.Context = 4;
        wrong.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Memory and I/O addresses are the 21 bits the board drives, so an origin near the top wraps.
    /// </summary>
    [TestMethod]
    public void PhysicalAddressesWrapAtTwoMegabytes()
    {
        LisaMmu mmu = new();
        Map(mmu, context: 0, segment: 5, origin: 0xFFF, limit: 0x700);
        mmu.IsSetup = false;

        mmu.Translate((5u << 17) | 0x0200, supervisor: true, write: false, out uint physical).Should().Be(LisaSpace.Memory);
        physical.Should().Be(0u);
    }

    private static void Map(LisaMmu mmu, int context, int segment, ushort origin, ushort limit)
    {
        int old = mmu.Context;
        mmu.Context = context;
        mmu.WriteOrigin(segment, origin);
        mmu.WriteLimit(segment, limit);
        mmu.Context = old;
    }
}
