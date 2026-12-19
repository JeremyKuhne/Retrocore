// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Hosting;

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
    [DataRow(W65C816BusAccess.MemoryLock | W65C816BusAccess.Data, true, false, BusOperation.Write, false)]
    public void TraceSeparatesPinsFromCompletedAccess(
        W65C816BusAccess access, bool rwbLow, bool stalled, BusOperation operation, bool opcodeFetch)
    {
        ProcessorCycle cycle = new(7, 0xFE_1234, 0x5A, access, rwbLow, stalled);

        cycle.Number.Should().Be(7);
        cycle.Address.Should().Be(0xFE_1234);
        cycle.Value.Should().Be(0x5A);
        cycle.W65C816Access.Should().Be(access);
        cycle.IsW65C816RwbLow.Should().Be(rwbLow);
        cycle.IsStalled.Should().Be(stalled);
        cycle.Operation.Should().Be(operation);
        cycle.IsOpcodeFetch.Should().Be(opcodeFetch);
        cycle.IsWord.Should().BeFalse();
        (cycle with { IsWord = false }).W65C816Access.Should().Be(access);
    }

    /// <summary>
    ///  Only the completed, qualified write hits the data breakpoint, not the modify clock or the held write.
    /// </summary>
    [TestMethod]
    public void OnlyCompletedQualifiedWriteHitsDataBreakpoint()
    {
        using DapTestClient client = new();
        (MethodInfo watch, IList hits) = WatchAddress(client, "write");

        ProcessorCycle modify = new(1, 0xC030, 0x5A, W65C816BusAccess.MemoryLock, rwbLow: true);
        modify.IsW65C816RwbLow.Should().BeTrue();
        modify.W65C816Access.Should().Be(W65C816BusAccess.MemoryLock);
        watch.Invoke(client.Session, [modify, null, hits, null]);
        hits.Count.Should().Be(0);

        watch.Invoke(client.Session, [modify with { Operation = BusOperation.Write }, null, hits, null]);
        hits.Count.Should().Be(0);

        ProcessorCycle write = new(3, 0xC030, 0x5A, W65C816BusAccess.MemoryLock | W65C816BusAccess.Data, rwbLow: true);
        ProcessorCycle held = write with { Number = 2, IsStalled = true };
        watch.Invoke(client.Session, [held, null, hits, null]);
        hits.Count.Should().Be(0);

        watch.Invoke(client.Session, [write, null, hits, null]);
        hits.Count.Should().Be(1);
    }

    /// <summary>
    ///  A copy cannot turn a qualified data read into an opcode fetch and hide it from a read watch.
    /// </summary>
    [TestMethod]
    public void CopiedDataReadStillHitsDataBreakpoint()
    {
        using DapTestClient client = new();
        (MethodInfo watch, IList hits) = WatchAddress(client, "read");

        ProcessorCycle read = new(1, 0xC030, 0x5A, W65C816BusAccess.Data, rwbLow: false);
        watch.Invoke(client.Session, [read with { IsOpcodeFetch = true }, null, hits, null]);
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
        ProcessorCycle releasedFetch = heldFetch with
        {
            Operation = BusOperation.Write,
            IsOpcodeFetch = false,
            IsStalled = false
        };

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
        legacy.W65C816Access.Should().BeNull();

        ProcessorCycle legacyCopy = legacy with
        {
            Address = uint.MaxValue,
            Value = ushort.MaxValue,
            Operation = BusOperation.Write,
            IsOpcodeFetch = false,
            IsWord = true
        };

        (legacyCopy.Address, legacyCopy.Value).Should().Be((uint.MaxValue, ushort.MaxValue));
        legacyCopy.Operation.Should().Be(BusOperation.Write);
        legacyCopy.IsOpcodeFetch.Should().BeFalse();
        legacyCopy.IsWord.Should().BeTrue();
    }

    /// <summary>
    ///  Even an unqualified clock's raw pins are limited to a 24-bit address and a byte value on a copy.
    /// </summary>
    /// <param name="address">The new raw address.</param>
    /// <param name="value">The new data value.</param>
    /// <param name="valid">Whether both values fit.</param>
    [TestMethod]
    [DataRow(0xFF_FFFFu, (ushort)0xFF, true)]
    [DataRow(0x100_0000u, (ushort)0xFF, false)]
    [DataRow(0xFF_FFFFu, (ushort)0x100, false)]
    public void CopyPreservesW65C816BusWidths(uint address, ushort value, bool valid)
    {
        ProcessorCycle cycle = new(1, 0, 0, W65C816BusAccess.None, rwbLow: false);
        if (valid)
        {
            ProcessorCycle copy = cycle with { Address = address, Value = value };
            (copy.Address, copy.Value).Should().Be((address, value));
        }
        else
        {
            Assert.ThrowsExactly<ArgumentOutOfRangeException>(() =>
            {
                _ = cycle with { Address = address, Value = value };
            });
        }
    }

    /// <summary>
    ///  The shared trace still fits two eight-byte slots after adding the sideband.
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
