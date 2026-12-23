// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

internal sealed partial class MacManagerCalls
{
    /// <summary>
    ///  Calls the Memory Manager.
    /// </summary>
    public void UseMemory()
    {
        uint handle = System("NewHandle", d0: 100).A0;
        System("GetHandleSize", handle).D0.Should().Be(100);
        System("SetHandleSize", handle, 5000).D0.Should().Be(0);
        System("GetHandleSize", handle).D0.Should().Be(5000);
        uint after = System("NewHandle", d0: 60).A0;
        System("SetHandleSize", handle, 9000).D0.Should().Be(0);
        System("SetHandleSize", handle, 51).D0.Should().Be(0);
        uint address = _calls.LongAt(handle) & 0xFF_FFFF;
        System("RecoverHandle", address).A0.Should().Be(handle);
        uint zone = System("GetZone").A0;
        System("HandleZone", handle).A0.Should().Be(zone);
        System("HLock", handle);
        System("SetHandleSize", handle, 20_000);
        if (_hasLargeRom)
        {
            System("MoveHHi", handle).D0.Should().Be(Error(-117), "a locked block isn't moved");
        }

        System("HUnlock", handle);
        if (_hasLargeRom)
        {
            System("MoveHHi", handle).D0.Should().Be(0);
            (_calls.LongAt(handle) & 0xFF_FFFF).Should().BeGreaterThan(address);
        }

        System("HPurge", handle);
        System("HNoPurge", handle);
        System("EmptyHandle", handle).D0.Should().Be(0);
        _calls.LongAt(handle).Should().Be(0);
        System("ReallocHandle", handle, 200).D0.Should().Be(0);
        System("GetHandleSize", handle).D0.Should().Be(200);
        if (_hasLargeRom)
        {
            System("HGetState", handle);
            System("HSetState", handle, 0x40);
        }

        System("DisposHandle", handle).D0.Should().Be(0);
        System("DisposHandle", after).D0.Should().Be(0);
        System("GetHandleSize", handle).D0.Should().Be(Error(-111), "the block is free");
        if (_hasLargeRom)
        {
            uint empty = System("NewEmptyHandle").A0;
            _calls.LongAt(empty).Should().Be(0);
            System("DisposHandle", empty);
        }

        uint pointer = System("NewPtr", d0: 1000).A0;
        System("GetPtrSize", pointer).D0.Should().Be(1000);
        System("SetPtrSize", pointer, 500).D0.Should().Be(0);
        System("SetPtrSize", pointer, 900).D0.Should().Be(0);
        System("PtrZone", pointer).A0.Should().Be(zone);
        System("MoreMasters");

        // Blocks with gaps between them, which move together, and some of which are purged.
        uint[] handles = [.. Enumerable.Range(1, 24).Select(index => System("NewHandle", d0: (uint)index * 300).A0)];
        for (int index = 0; index < handles.Length; index += 3) { System("DisposHandle", handles[index]); }
        for (int index = 1; index < handles.Length; index += 3) { System("HPurge", handles[index]); }
        System("FreeMem").D0.Should().BeGreaterThan(1000);
        System("MaxBlock").D0.Should().BeGreaterThan(1000);
        if (_hasLargeRom)
        {
            System("PurgeSpace").D0.Should().BeGreaterThan(1000);
            System("StackSpace").D0.Should().BeGreaterThan(1000);
        }

        System("NewPtr", d0: 700).D0.Should().Be(0);
        System("ResrvMem", d0: 4000).D0.Should().Be(0);
        if (_hasLargeRom)
        {
            System("MoveHHi", handles[2]).D0.Should().Be(0);
            System("MoveHHi", handles[5]).D0.Should().Be(0);
        }

        System("CompactMem", d0: 0x7FFF_FFFF).D0.Should().BeGreaterThan(1000);
        System("PurgeMem", d0: 60_000);
        _calls.LongAt(handles[1]).Should().Be(0, "it was purged");
        System("SetHandleSize", handles[2], 30_000);
        System("MaxMem").D0.Should().BeGreaterThan(1000);
        if (_hasLargeRom) { System("MaxApplZone"); }

        // A program's grow zone function that finds nothing: it is asked for more than there is.
        System("SetGrowZone", _calls.Words(0x205F, 0x588F, 0x4297, 0x4ED0)).D0.Should().Be(0);
        System("NewHandle", d0: 900_000).D0.Should().Be(Error(-108));
        System("NewPtr", d0: 900_000).D0.Should().Be(Error(-108));
        System("SetHandleSize", handles[2], 900_000).D0.Should().Be(Error(-108));
        System("SetGrowZone").D0.Should().Be(0);
        foreach (int index in Enumerable.Range(0, 24).Where(index => index % 3 != 0))
        {
            System("DisposHandle", handles[index]);
        }

        // A small zone, with a routine that is told of blocks that are purged.
        uint start = _calls.Bytes(new byte[6000]);
        uint warned = _calls.Words(0, 0);
        uint end = start + 6000;
        uint request = _calls.Words((int)(start >> 16), (int)start, (int)(end >> 16), (int)end, 4, 0, 0);
        System("InitZone", request).D0.Should().Be(0);
        System("GetZone").A0.Should().Be(start);
        const uint PurgeWarning = 40;
        _calls.SetLong(start + PurgeWarning, _calls.Words(0x52B9, (int)(warned >> 16), (int)warned, 0x2E9F, 0x4E75));
        uint[] small = [.. Enumerable.Range(0, 5).Select(_ => System("NewHandle", d0: 900).A0)];
        System("HPurge", small[1]);
        System("HPurge", small[2]);
        System("NewHandle", d0: 1500).D0.Should().Be(0);
        _calls.LongAt(warned).Should().BeGreaterThan(0);
        System("SetZone", zone).D0.Should().Be(0);

        // Copies of all kinds, whose bytes may overlap.
        uint memory = _calls.Bytes(new byte[1200]);
        byte[] bytes = [.. Enumerable.Range(0, 1200).Select(index => (byte)(index * 7 + index / 256))];
        foreach (int length in (int[])[0, 1, 2, 3, 11, 12, 31, 64, 65, 200, 513])
        {
            foreach ((int from, int to) in ((int, int)[])
                [(0, 600), (1, 601), (0, 601), (1, 600), (10, 14), (14, 10), (11, 14), (15, 10), (40, 100), (100, 40)])
            {
                bytes.CopyTo(machine.Bus.Ram[(int)memory..]);
                System("BlockMove", memory + (uint)from, (uint)length, memory + (uint)to).D0.Should().Be(0);
                byte[] expected = [.. bytes];
                bytes.AsSpan(from, length).CopyTo(expected.AsSpan(to));
                _calls.BytesAt(memory, bytes.Length).Should().Equal(expected, $"of {length} bytes from {from} to {to}");
            }
        }
    }
}
