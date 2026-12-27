// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;
using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  The signalled bus contract: <see cref="BusResponse"/>, the 68000's <see cref="M68000BusAccess"/>, and the flat
///  test bus a 68000 core runs over.
/// </summary>
[TestClass]
public class SignaledBusTests
{
    /// <summary>
    ///  The default response is an acknowledge with no wait, and waits add up within a byte.
    /// </summary>
    [TestMethod]
    public void ResponsesCarryTheirEndingAndWait()
    {
        Unsafe.SizeOf<BusResponse>().Should().Be(4);
        default(BusResponse).Should().Be(BusResponse.Acknowledged);
        BusResponse.Acknowledged.WaitClocks.Should().Be(0);
        BusResponse.Peripheral.Ending.Should().Be(BusEnding.Peripheral);
        BusResponse.BusError.Ending.Should().Be(BusEnding.BusError);

        BusResponse late = BusResponse.AcknowledgedAfter(2);
        late.Should().Be(new BusResponse(BusEnding.Acknowledged, 2));
        late.Delayed(3).WaitClocks.Should().Be(5);
        BusResponse.BusError.Delayed(4).Should().Be(new BusResponse(BusEnding.BusError, 4));
        (late with { Ending = BusEnding.Peripheral }).Should().Be(new BusResponse(BusEnding.Peripheral, 2));
        (BusEnding ending, byte waits) = late with { Ending = BusEnding.BusError, WaitClocks = 255 };
        (ending, waits).Should().Be((BusEnding.BusError, byte.MaxValue));

        Action negative = () => BusResponse.AcknowledgedAfter(-1);
        negative.Should().Throw<ArgumentOutOfRangeException>();
        Action wide = () => BusResponse.AcknowledgedAfter(255).Delayed(1);
        wide.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Every valid function code, strobe and read-modify-write combination packs into a byte and reads back.
    /// </summary>
    [TestMethod]
    public void AccessesPackIntoAByte()
    {
        Unsafe.SizeOf<M68000BusAccess>().Should().Be(1);
        M68000FunctionCode[] codes =
        [
            M68000FunctionCode.UserData,
            M68000FunctionCode.UserProgram,
            M68000FunctionCode.SupervisorData,
            M68000FunctionCode.SupervisorProgram,
            M68000FunctionCode.CpuSpace
        ];

        HashSet<M68000BusAccess> seen = [];
        foreach (M68000FunctionCode code in codes)
        {
            foreach (M68000DataStrobes strobes in (M68000DataStrobes[])[M68000DataStrobes.Lower, M68000DataStrobes.Upper, M68000DataStrobes.Word])
            {
                foreach (bool readModifyWrite in (bool[])[false, true])
                {
                    M68000BusAccess access = new(code, strobes, readModifyWrite);
                    access.FunctionCode.Should().Be(code);
                    access.Strobes.Should().Be(strobes);
                    access.IsReadModifyWrite.Should().Be(readModifyWrite);
                    access.IsByte.Should().Be(strobes != M68000DataStrobes.Word);
                    access.IsSupervisor.Should().Be(code >= M68000FunctionCode.SupervisorData);
                    access.IsProgram.Should().Be(code is M68000FunctionCode.UserProgram or M68000FunctionCode.SupervisorProgram);
                    access.IsInterruptAcknowledge.Should().Be(code == M68000FunctionCode.CpuSpace);
                    seen.Add(access).Should().BeTrue("each combination is distinct");
                }
            }
        }

        seen.Should().HaveCount(30);
    }

    /// <summary>
    ///  Reserved function codes and cycles without a strobe are rejected.
    /// </summary>
    /// <param name="code">The function code.</param>
    /// <param name="strobes">The strobes.</param>
    [TestMethod]
    [DataRow((byte)0, M68000DataStrobes.Word)]
    [DataRow((byte)3, M68000DataStrobes.Word)]
    [DataRow((byte)4, M68000DataStrobes.Word)]
    [DataRow((byte)8, M68000DataStrobes.Word)]
    [DataRow((byte)1, M68000DataStrobes.None)]
    [DataRow((byte)1, (M68000DataStrobes)4)]
    public void InvalidAccessesAreRejected(byte code, M68000DataStrobes strobes)
    {
        Action create = () => _ = new M68000BusAccess((M68000FunctionCode)code, strobes);
        create.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A byte cycle drives UDS for an even address and LDS for an odd one, and its byte is on that half of the bus.
    /// </summary>
    [TestMethod]
    public void BytesUseTheHalfTheirStrobeSelects()
    {
        M68000BusAccess even = M68000BusAccess.ForByte(M68000FunctionCode.UserData, 0x1000);
        M68000BusAccess odd = M68000BusAccess.ForByte(M68000FunctionCode.UserData, 0x1001, readModifyWrite: true);
        even.Strobes.Should().Be(M68000DataStrobes.Upper);
        odd.Strobes.Should().Be(M68000DataStrobes.Lower);
        odd.IsReadModifyWrite.Should().BeTrue();
        even.ByteOf(0x12_34).Should().Be(0x12);
        odd.ByteOf(0x12_34).Should().Be(0x34);
        M68000BusAccess.ForWord(M68000FunctionCode.SupervisorProgram).Strobes.Should().Be(M68000DataStrobes.Word);
    }

    /// <summary>
    ///  The test bus is big-endian, writes only the strobed halves, mirrors past its size, records every cycle, and
    ///  ends cycles as told, reading and writing nothing on a bus error.
    /// </summary>
    [TestMethod]
    public void TestBusIsBigEndianAndRecordsEachCycle()
    {
        M68000TestBus bus = new(size: 0x1_0000);
        bus.Load(0x0400, 0x4E71, 0xBEEF);
        M68000BusAccess data = M68000BusAccess.ForWord(M68000FunctionCode.SupervisorData);

        Read(bus, 0x0400, data, out ushort word).Should().Be(BusResponse.Acknowledged);
        word.Should().Be(0x4E71);
        Read(bus, 0x1_0402, data, out ushort mirrored);
        mirrored.Should().Be(0xBEEF, "a 64K bus mirrors above $FFFF");

        bus.Write(0x0400, M68000BusAccess.ForByte(M68000FunctionCode.UserData, 0x0400), 0xAAAA);
        bus.Write(0x0402, M68000BusAccess.ForByte(M68000FunctionCode.UserData, 0x0403), 0x5555);
        bus.Memory[0x0400..0x0404].Should().Equal(0xAA, 0x71, 0xBE, 0x55);

        bus.Respond = (address, access, operation) => address switch
        {
            0x2000 => BusResponse.BusError,
            0x3000 when access.IsInterruptAcknowledge => BusResponse.Peripheral.Delayed(1),
            _ => BusResponse.AcknowledgedAfter(2)
        };

        bus.Memory[0x2000] = 0x77;
        Read(bus, 0x2000, data, out ushort failed).Should().Be(BusResponse.BusError);
        failed.Should().Be(0);
        bus.Write(0x2000, data, 0x1234).Should().Be(BusResponse.BusError);
        bus.Memory[0x2000].Should().Be(0x77, "a write that ends in a bus error writes nothing");
        M68000BusAccess acknowledge = new(M68000FunctionCode.CpuSpace, M68000DataStrobes.Lower);
        Read(bus, 0x3000, acknowledge, out _).Should().Be(new BusResponse(BusEnding.Peripheral, 1));
        Read(bus, 0x0400, data, out _).WaitClocks.Should().Be(2);

        bus.Cycles.Should().HaveCount(8);
        M68000BusAccess upper = M68000BusAccess.ForByte(M68000FunctionCode.UserData, 0x0400);
        bus.Cycles[2].Should().Be((0x0400u, upper, (ushort)0xAAAA, BusOperation.Write, BusResponse.Acknowledged));

        Action odd = () => bus.Read(0x0401, data, out _);
        odd.Should().Throw<ArgumentException>().WithMessage("*no A0*");
    }

    // Reads through the interface, as a core constrained to it does.
    private static BusResponse Read<TBus>(TBus bus, uint address, M68000BusAccess access, out ushort value)
        where TBus : ISignaledBus<uint, ushort, M68000BusAccess>
    {
        return bus.Read(address, access, out value);
    }
}
