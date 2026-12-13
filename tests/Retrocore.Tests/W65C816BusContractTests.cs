// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections;
using System.Reflection;
using System.Text.Json.Nodes;
using Retrocore.Debug;

namespace Retrocore.Tests;

/// <summary>
///  Checks that a W65C816S clock can preserve its pin levels without reporting a memory transfer.
/// </summary>
[TestClass]
public class W65C816BusContractTests
{
    /// <summary>
    ///  The qualifier pins, not RWB alone, determine whether this clock completed a memory access.
    /// </summary>
    /// <param name="access">The asserted sideband pins.</param>
    /// <param name="rwbLow">Whether RWB is low.</param>
    /// <param name="stalled">Whether the CPU was held.</param>
    /// <param name="operation">The expected memory operation.</param>
    /// <param name="opcodeFetch">Whether the clock completed an opcode fetch.</param>
    [TestMethod]
    [DataRow(W65C816BusAccess.None, false, false, BusOperation.None, false)]
    [DataRow(W65C816BusAccess.None, false, true, BusOperation.None, false)]
    [DataRow(W65C816BusAccess.VectorPull, false, false, BusOperation.None, false)]
    [DataRow(W65C816BusAccess.VectorPull | W65C816BusAccess.Data, false, false, BusOperation.Read, false)]
    [DataRow(W65C816BusAccess.Program, false, false, BusOperation.Read, false)]
    [DataRow(W65C816BusAccess.OpcodeFetch, false, false, BusOperation.Read, true)]
    [DataRow(W65C816BusAccess.OpcodeFetch, false, true, BusOperation.None, false)]
    [DataRow(W65C816BusAccess.MemoryLock | W65C816BusAccess.Data, true, true, BusOperation.None, false)]
    public void TraceSeparatesPinsFromCompletedAccess(
        W65C816BusAccess access, bool rwbLow, bool stalled, BusOperation operation, bool opcodeFetch)
    {
        ProcessorCycle cycle = new(7, 0xFE_1234, 0x5A, access, rwbLow, stalled);

        cycle.Address.Should().Be(0xFE_1234);
        cycle.Value.Should().Be(0x5A);
        cycle.W65C816Access.Should().Be(access);
        cycle.IsW65C816RwbLow.Should().Be(rwbLow);
        cycle.IsStalled.Should().Be(stalled);
        cycle.Operation.Should().Be(operation);
        cycle.IsOpcodeFetch.Should().Be(opcodeFetch);
    }

    /// <summary>
    ///  A data breakpoint ignores the RWB-low modify clock and sees the qualified write to the same address.
    /// </summary>
    [TestMethod]
    public void UnqualifiedRwbLowDoesNotHitDataBreakpoint()
    {
        using DapTestClient client = new();
        JsonObject response = client.Request("setDataBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["dataId"] = "mem:C030:1", ["accessType"] = "write" })
        });

        (response["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();

        const BindingFlags PrivateInstance = BindingFlags.Instance | BindingFlags.NonPublic;
        MethodInfo watch = typeof(DebugSession).GetMethod("Watch", PrivateInstance)
            ?? throw new AssertFailedException("No Watch method.");

        IList hits = typeof(DebugSession).GetField("_dataHits", PrivateInstance)?.GetValue(client.Session) as IList
            ?? throw new AssertFailedException("No data breakpoint hit list.");

        ProcessorCycle modify = new(1, 0xC030, 0x5A, W65C816BusAccess.MemoryLock, rwbLow: true);
        modify.IsW65C816RwbLow.Should().BeTrue();
        modify.W65C816Access.Should().Be(W65C816BusAccess.MemoryLock);
        watch.Invoke(client.Session, [modify, null, hits]);
        hits.Count.Should().Be(0);

        ProcessorCycle write = new(2, 0xC030, 0x5A, W65C816BusAccess.MemoryLock | W65C816BusAccess.Data, rwbLow: true);
        watch.Invoke(client.Session, [write, null, hits]);
        hits.Count.Should().Be(1);
    }

    /// <summary>
    ///  Marking a qualified read as stalled suppresses its operation and opcode-fetch classification without
    ///  changing the existing behavior for cycles whose W65C816 pins are absent.
    /// </summary>
    [TestMethod]
    public void StalledQualifiedCyclesAreNotReportedAsCompletedTransfers()
    {
        ProcessorCycle read = new(1, 0x1234, 0xEA, W65C816BusAccess.OpcodeFetch, rwbLow: false);
        ProcessorCycle stalledRead = read with { IsStalled = true };
        stalledRead.Operation.Should().Be(BusOperation.None);
        stalledRead.IsOpcodeFetch.Should().BeFalse();
        (stalledRead with { IsStalled = false }).Operation.Should().Be(BusOperation.Read);
        (stalledRead with { IsStalled = false }).IsOpcodeFetch.Should().BeTrue();

        ProcessorCycle heldFetch = new(1, 0x1234, 0xEA, W65C816BusAccess.OpcodeFetch, rwbLow: false, isStalled: true);
        ProcessorCycle releasedFetch = heldFetch with { IsStalled = false };
        releasedFetch.Operation.Should().Be(BusOperation.Read);
        releasedFetch.IsOpcodeFetch.Should().BeTrue();

        ProcessorCycle write = new(2, 0x1234, 0x5A, W65C816BusAccess.Data, rwbLow: true);
        (write with { IsStalled = true }).Operation.Should().Be(BusOperation.None);

        ProcessorCycle legacy = new()
        {
            Operation = BusOperation.Read,
            IsOpcodeFetch = true,
            IsStalled = true
        };

        legacy.Operation.Should().Be(BusOperation.Read);
        legacy.IsOpcodeFetch.Should().BeTrue();
    }
}
