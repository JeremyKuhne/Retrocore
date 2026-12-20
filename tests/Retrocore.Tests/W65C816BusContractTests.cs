// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;
using Retrocore.Cpu.W65C816;
using Retrocore.Debug;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Checks that a W65C816S clock reports a memory transfer only when its pins complete one.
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
    [DataRow(W65C816BusAccess.MemoryLock, true, false, BusOperation.None, false)]
    [DataRow(W65C816BusAccess.MemoryLock | W65C816BusAccess.Data, true, true, BusOperation.None, false)]
    [DataRow(W65C816BusAccess.MemoryLock | W65C816BusAccess.Data, true, false, BusOperation.Write, false)]
    public void TraceSeparatesPinsFromCompletedAccess(
        W65C816BusAccess access, bool rwbLow, bool stalled, BusOperation operation, bool opcodeFetch)
    {
        ProcessorCycle cycle = Cycle(7, 0xFE_1234, 0x5A, access, rwbLow, stalled);

        cycle.Number.Should().Be(7);
        cycle.Address.Should().Be(0xFE_1234);
        cycle.Value.Should().Be(0x5A);
        cycle.IsStalled.Should().Be(stalled);
        cycle.Operation.Should().Be(operation);
        cycle.IsOpcodeFetch.Should().Be(opcodeFetch);
        cycle.IsWord.Should().BeFalse();
    }

    /// <summary>
    ///  Only the completed, qualified write hits the data breakpoint, not the modify clock or the held write.
    /// </summary>
    [TestMethod]
    public void OnlyCompletedQualifiedWriteHitsDataBreakpoint()
    {
        using DapTestClient client = new();
        (MethodInfo watch, IList hits) = WatchAddress(client, "write");

        ProcessorCycle modify = Cycle(1, 0xC030, 0x5A, W65C816BusAccess.MemoryLock, rwbLow: true);
        watch.Invoke(client.Session, [modify, null, hits, null]);
        hits.Count.Should().Be(0);

        const W65C816BusAccess LockedData = W65C816BusAccess.MemoryLock | W65C816BusAccess.Data;
        ProcessorCycle held = Cycle(2, 0xC030, 0x5A, LockedData, rwbLow: true, stalled: true);
        watch.Invoke(client.Session, [held, null, hits, null]);
        hits.Count.Should().Be(0);

        ProcessorCycle write = Cycle(3, 0xC030, 0x5A, LockedData, rwbLow: true);
        watch.Invoke(client.Session, [write, null, hits, null]);
        hits.Count.Should().Be(1);
    }

    /// <summary>
    ///  The shared trace still fits two eight-byte slots.
    /// </summary>
    [TestMethod]
    public void TraceRemainsSixteenBytes()
    {
        Unsafe.SizeOf<ProcessorCycle>().Should().Be(16);
    }

    /// <summary>
    ///  One 68000 word write hits separate watches on both the even and the odd byte.
    /// </summary>
    [TestMethod]
    public void WordWriteHitsBothWatchedByteLanes()
    {
        string folder = LisaDebugTargetTests.RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new() { ["machine"] = "lisa", ["romDirectory"] = folder, ["stopOnEntry"] = true });

            JsonArray watches =
            [
                new JsonObject { ["dataId"] = "mem:FC8000:1", ["accessType"] = "write" },
                new JsonObject { ["dataId"] = "mem:FC8001:1", ["accessType"] = "write" }
            ];

            JsonObject response = client.Request("setDataBreakpoints", new() { ["breakpoints"] = watches });
            JsonArray set = response.Array("breakpoints") ?? [];
            set.Select(item => item?["verified"]?.GetValue<bool>()).Should().Equal(true, true);

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.String("description").Should().Be("Wrote $0900 to $FC8000-$FC8001.");
            (stop.Array("hitBreakpointIds") ?? []).Select(item => (int?)item?.GetValue<int>())
                .Should().BeEquivalentTo(set.Select(item => item.Int("id")));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static ProcessorCycle Cycle(
        ulong number, uint address, byte value, W65C816BusAccess access, bool rwbLow, bool stalled = false)
    {
        return W65C816Processor<W65C816ProcessorTests.TestBus>.Cycle(number, address, value, access, rwbLow, stalled);
    }

    private static (MethodInfo Watch, IList Hits) WatchAddress(DapTestClient client, string accessType)
    {
        JsonObject response = client.Request("setDataBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["dataId"] = "mem:C030:1", ["accessType"] = accessType })
        });

        (response["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();

        const BindingFlags PrivateInstance = BindingFlags.Instance | BindingFlags.NonPublic;
        MethodInfo watch = typeof(DebugSession).GetMethod("Watch", PrivateInstance)
            ?? throw new AssertFailedException("No Watch method.");

        IList hits = typeof(DebugSession).GetField("_dataHits", PrivateInstance)?.GetValue(client.Session) as IList
            ?? throw new AssertFailedException("No data breakpoint hit list.");

        return (watch, hits);
    }
}
