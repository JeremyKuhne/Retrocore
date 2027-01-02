// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  The 68030's caches and its bus cycles for ports of each size (MC68030UM sections 6 and 7).
/// </summary>
[TestClass]
public sealed class M68030MemoryTests
{
    private const uint Data = 0x4000;
    private const uint DataCache = 0x0100;

    /// <summary>
    ///  Whatever the port and alignment, an operand is the same, in as many cycles as table 7-6 has.
    /// </summary>
    /// <param name="port">The port's size.</param>
    /// <param name="offset">The operand's address in its longword.</param>
    /// <param name="cycles">The cycles for a longword.</param>
    [TestMethod]
    [DataRow(M68030PortSize.Long, 0, 1)]
    [DataRow(M68030PortSize.Long, 1, 2)]
    [DataRow(M68030PortSize.Long, 2, 2)]
    [DataRow(M68030PortSize.Long, 3, 2)]
    [DataRow(M68030PortSize.Word, 0, 2)]
    [DataRow(M68030PortSize.Word, 1, 3)]
    [DataRow(M68030PortSize.Word, 2, 2)]
    [DataRow(M68030PortSize.Word, 3, 3)]
    [DataRow(M68030PortSize.Byte, 0, 4)]
    [DataRow(M68030PortSize.Byte, 1, 4)]
    public void PortsAndAlignment(M68030PortSize port, int offset, int cycles)
    {
        var machine = new M68030TestMachine("MOVE.L [A0],D0", "MOVE.L D1,[A0]");
        machine.Bus.Port = port;
        uint address = Data + (uint)offset;
        machine.WriteLong(address, 0x12345678);
        machine.Registers = machine.Registers with { A0 = address, D1 = 0x9ABCDEF0 };
        machine.Step(2);
        machine.Registers.D0.Should().Be(0x12345678);
        machine.ReadLong(address).Should().Be(0x9ABCDEF0);
        machine.Bus.Memory[address - 1].Should().Be(0);
        machine.Bus.Memory[address + 4].Should().Be(0);
        machine.Bus.DataCycles.Count(cycle => !cycle.IsWrite).Should().Be(cycles);
        machine.Bus.DataCycles.Count(cycle => cycle.IsWrite).Should().Be(cycles);
    }

    /// <summary>
    ///  A read fills a whole longword of the data cache, which writes go through and change.
    /// </summary>
    [TestMethod]
    public void DataCacheIsWrittenThrough()
    {
        var machine = new M68030TestMachine("MOVE.B [A0],D0", "MOVE.W D1,[2,A0]", "MOVE.L [A0],D2");
        machine.WriteLong(Data, 0x12345678);
        machine.Registers = machine.Registers with { CacheControl = DataCache, A0 = Data, D1 = 0xABCD };
        machine.Step(3);
        machine.Registers.D2.Should().Be(0x1234ABCD);
        machine.ReadLong(Data).Should().Be(0x1234ABCD);
        machine.Bus.DataCycles.Should().HaveCount(2);
    }

    /// <summary>
    ///  Memory that changes behind the cache is seen only after CACR clears the entry or the cache, and never with the
    ///  cache off. Supervisor and user data are apart.
    /// </summary>
    /// <param name="clear">What MOVEC writes to CACR.</param>
    /// <param name="address">The address in CAAR.</param>
    /// <param name="fresh">Whether the next read sees memory.</param>
    [TestMethod]
    [DataRow(0x0100, 0x4000, false)]
    [DataRow(0x0900, 0x0000, true)]
    [DataRow(0x0500, 0x4000, true)]
    [DataRow(0x0500, 0x4004, false)]
    [DataRow(0x0000, 0x0000, true)]
    public void ClearingTheDataCache(int clear, int address, bool fresh)
    {
        var machine = new M68030TestMachine("MOVE.L [A0],D0", "MOVEC D1,CAAR", "MOVEC D2,CACR", "MOVE.L [A0],D3");
        machine.Registers = machine.Registers with
        {
            CacheControl = DataCache,
            A0 = Data,
            D1 = (uint)address,
            D2 = (uint)clear
        };

        machine.Step(3);
        machine.WriteLong(Data, 0x55);
        machine.Step();
        machine.Registers.D3.Should().Be(fresh ? 0x55u : 0);
    }

    /// <summary>
    ///  CDIS turns both caches off, whatever CACR says, and they have what they had when it is negated.
    /// </summary>
    [TestMethod]
    public void CacheDisableInput()
    {
        var machine = new M68030TestMachine("MOVE.L [A0],D0", "MOVE.L [A0],D1", "MOVEC CACR,D2", "MOVE.L [A0],D3");
        machine.WriteLong(Data, 0x1234);
        machine.Registers = machine.Registers with { CacheControl = DataCache | 1, A0 = Data };
        machine.Step();
        machine.WriteLong(Data, 0x55);
        machine.Cpu.CachesDisabled = true;
        machine.Step(2);
        machine.Registers.D1.Should().Be(0x55, "the cache isn't used");
        machine.Registers.D2.Should().Be(DataCache | 1, "the register is as it was written");
        machine.Registers.CacheControl.Should().Be(DataCache | 1);

        machine.Cpu.CachesDisabled = false;
        machine.Step();
        machine.Registers.D3.Should().Be(0x1234, "the cache kept what it had");
    }

    /// <summary>
    ///  A cached read that misses a whole line asks for a burst, and a memory that agrees gives all four longwords.
    /// </summary>
    /// <param name="bursts">Whether the memory bursts.</param>
    /// <param name="filled">The longwords read.</param>
    [TestMethod]
    [DataRow(true, 4)]
    [DataRow(false, 1)]
    public void BurstsFillALine(bool bursts, int filled)
    {
        var machine = new M68030TestMachine("MOVE.L [A0],D0", "MOVE.L [-4,A0],D1");
        machine.Bus.Bursts = bursts;
        machine.WriteLong(Data + 4, 0x1111);
        machine.WriteLong(Data + 8, 0x2222);
        machine.Registers = machine.Registers with { CacheControl = 0x1100, A0 = Data + 8 };
        machine.Step();
        machine.Bus.DataCycles.Select(cycle => cycle.Address)
            .Should().Equal(((uint[])[Data + 8, Data + 12, Data, Data + 4]).Take(filled));

        machine.Step();
        machine.Registers.D1.Should().Be(0x1111);
        machine.Bus.DataCycles.Should().HaveCount(bursts ? 4 : 2);
    }

    /// <summary>
    ///  The first part of an operand in two lines asks for no burst, and the second one does.
    /// </summary>
    [TestMethod]
    public void NoBurstForTheFirstOfTwoLines()
    {
        var machine = new M68030TestMachine("MOVE.L [A0],D0");
        machine.Bus.Bursts = true;
        machine.WriteLong(Data + 14, 0x12345678);
        machine.Registers = machine.Registers with { CacheControl = 0x1100, A0 = Data + 14 };
        machine.Step();
        machine.Registers.D0.Should().Be(0x12345678);
        machine.Bus.DataCycles.Select(cycle => cycle.Address)
            .Should().Equal(Data + 14, Data + 16, Data + 20, Data + 24, Data + 28);
    }

    /// <summary>
    ///  The second part of an operand waits for the whole burst that brings it (6.1.3.2).
    /// </summary>
    [TestMethod]
    public void BurstDataWaitsForItsEnd()
    {
        int Time(uint address)
        {
            var machine = new M68030TestMachine("MOVE.L [A0],D0", "MOVEQ #1,D1");
            machine.Bus.Bursts = true;
            machine.Registers = machine.Registers with { CacheControl = 0x1100, A0 = address };
            machine.Step();
            return machine.Step() + (int)machine.Cpu.Clocks;
        }

        // Three more cycles of a clock each.
        (Time(Data + 2) - Time(Data)).Should().BeInRange(3, 6);
    }

    /// <summary>
    ///  A cycle that only fills the cache from a narrow port can fail without an exception.
    /// </summary>
    [TestMethod]
    public void FailedCacheFillIsIgnored()
    {
        var machine = new M68030TestMachine("MOVE.W [A0],D0", "MOVE.W [A0],D1");
        machine.Bus.Port = M68030PortSize.Word;
        machine.WriteLong(Data, 0x12345678);
        machine.Registers = machine.Registers with { CacheControl = DataCache, A0 = Data };
        machine.Bus.Respond = cycle => cycle.Address == Data + 2 ? M68030BusResponse.BusError : null;
        machine.Step(2);
        machine.Registers.D1.Should().Be(0x1234);
        machine.Bus.DataCycles.Select(cycle => cycle.Address).Should().Equal(Data, Data + 2, Data, Data + 2);
    }

    /// <summary>
    ///  A device that asserts CIIN stays out of the cache, and so do the reads of TAS.
    /// </summary>
    [TestMethod]
    public void CacheInhibit()
    {
        var machine = new M68030TestMachine("MOVE.L [A0],D0", "MOVE.L [A0],D0", "TAS [A1]", "TAS [A1]");
        machine.Bus.Respond = cycle => cycle.Address == Data
            ? new M68030BusResponse(0) { IsCacheInhibited = true }
            : null;

        machine.Registers = machine.Registers with { CacheControl = DataCache, A0 = Data, A1 = Data + 16 };
        machine.Step(4);
        machine.Bus.DataCycles.Count(cycle => cycle.Address == Data).Should().Be(2);
        machine.Bus.DataCycles.Count(cycle => cycle.Address == Data + 16).Should().Be(4);
        machine.Bus.DataCycles.Where(cycle => cycle.Address == Data + 16)
            .Should().OnlyContain(cycle => cycle.Access.IsReadModifyWrite);
    }

    /// <summary>
    ///  Code runs from the instruction cache until it is cleared, even if its memory changes.
    /// </summary>
    [TestMethod]
    public void InstructionCacheKeepsOldCode()
    {
        var machine = new M68030TestMachine("Loop: ADDQ.L #1,D0", "BRA Loop");
        machine.Registers = machine.Registers with { CacheControl = 0x0001 };
        machine.Step(4);
        int cycles = machine.Bus.Cycles.Count;
        machine.Load(M68030TestMachine.Program, "SUBQ.L #1,D0");
        machine.Step(4);
        machine.Registers.D0.Should().Be(4);
        machine.Bus.Cycles.Should().HaveCount(cycles);
    }
}
