// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // CACR's bits (MC68030UM 6.3.1).
    private const uint EnableInstructionCache = 1 << 0;
    private const uint FreezeInstructionCache = 1 << 1;
    private const uint ClearInstructionEntry = 1 << 2;
    private const uint ClearInstructionCache = 1 << 3;
    private const uint InstructionBurst = 1 << 4;
    private const uint EnableDataCache = 1 << 8;
    private const uint FreezeDataCache = 1 << 9;
    private const uint ClearDataEntry = 1 << 10;
    private const uint ClearDataCache = 1 << 11;
    private const uint DataBurst = 1 << 12;
    private const uint WriteAllocate = 1 << 13;

    // The bits that read back as written.
    private const uint CacheControlKept = 0x3313;

    // A bus cycle in the instruction timing tables.
    private const int BusClocks = 2;

    private M68030CacheLines _instructionCache;
    private M68030CacheLines _dataCache;

    // The time at which the processor has done all but the writes still in the bus controller.
    private long _clocks;

    // The last part of that time in which the next instruction may already run: its tail, in the manual's words.
    private int _tail;

    // When the bus has done the cycles given to it, and when the last write given to it starts.
    private long _busFree;
    private long _writeStart;

    // The line that the last burst of each cache filled, and when it was done.
    private uint _instructionBurstLine;
    private long _instructionBurstEnd;
    private uint _dataBurstLine;
    private long _dataBurstEnd;

    // Whether the last operand read used the bus, and the clocks it waited there.
    private bool _usedBus;
    private int _waited;

    // The two longwords of the instruction stream that the pipe has words of, and when each is there. A longword whose
    // cycle failed is never there, and takes the exception when something wants it.
    private uint _pipeAddress;
    private uint _pipe0;
    private uint _pipe1;
    private long _pipeReady0;
    private long _pipeReady1;
    private bool _refill;

    // The function codes for operands and instructions.
    private int DataSpace => (int)(_system >> 11 & 4) | 1;

    private int ProgramSpace => (int)(_system >> 11 & 4) | 2;

    // Counts clocks with a head and a tail (equation 11-2): the head runs in the tail of what came before.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void Charge(int head, int tail, int clocks)
    {
        _clocks += clocks - Math.Min(head, _tail);
        _tail = tail;
    }

    // The next word of the instruction stream.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private uint FetchWord()
    {
        uint offset = _pc - _pipeAddress;
        if (offset >= 4)
        {
            AdvancePipe();
            offset -= 4;
        }

        if (_pipeReady0 > _clocks - _tail) { WaitForPipe(); }
        _pc += 2;
        return offset == 0 ? _pipe0 >> 16 : _pipe0 & 0xFFFF;
    }

    private uint FetchLong()
    {
        uint high = FetchWord();
        return (high << 16) | FetchWord();
    }

    private void AdvancePipe()
    {
        _pipe0 = _pipe1;
        _pipeReady0 = _pipeReady1;
        _pipeAddress += 4;
        _pipe1 = Prefetch(_pipeAddress + 4, out _pipeReady1);
    }

    private void WaitForPipe()
    {
        if (_pipeReady0 == long.MaxValue)
        {
            InstructionFault();
            return;
        }

        // The overlap with the instruction before lasts only from the word's arrival on.
        long late = _pipeReady0 - _clocks;
        if (late >= 0)
        {
            _clocks += late;
            _tail = 0;
        }
        else
        {
            _tail = (int)-late;
        }
    }

    // Goes on at another address: the pipe is filled from there. The 68030 reads three words first, which are always in
    // two longwords.
    private void Jump(uint target)
    {
        _flowChanged = true;
        _stageMask = 0;
        if ((target & 1) != 0) { AddressError(target); }

        FillPipe(target);
    }

    private void FillPipe(uint target)
    {
        _pc = target;
        _pipeAddress = target & ~3u;
        _pipe0 = Prefetch(_pipeAddress, out _pipeReady0);
        _pipe1 = Prefetch(_pipeAddress + 4, out _pipeReady1);
        if (_pipeReady0 < _pipeReady1 && _pipeReady1 != long.MaxValue) { _pipeReady0 = _pipeReady1; }
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private uint Prefetch(uint address, out long ready)
    {
        if (_stageMask != 0 && address == _stageAddress) { return PrefetchStages(address, out ready); }

        if ((_cacheControl & EnableInstructionCache) != 0)
        {
            uint tag = M68030CacheLines.Tag(address, (int)(_system >> 13) & 1);
            if (_instructionCache.TryRead(address, tag, out uint value))
            {
                ready = (address & ~15u) == _instructionBurstLine ? _instructionBurstEnd : long.MinValue;
                return value;
            }
        }

        return PrefetchFromBus(address, out ready);
    }

    // Reads a longword of instructions while the processor goes on with the instruction it has.
    private uint PrefetchFromBus(uint address, out long ready)
    {
        long processor = _clocks;
        long start = Math.Max(_clocks - BusClocks, _busFree);
        _clocks = start;
        uint physical = address;
        bool isInhibited = false;
        if (_translates)
        {
            bool translated = TryTranslate(
                address,
                ProgramSpace,
                write: false,
                locked: false,
                out physical,
                out isInhibited);

            // The processor stops for a table search (9.5.2).
            if (_clocks != start) { processor = Math.Max(processor, _clocks); }
            if (!translated)
            {
                _busFree = _clocks;
                _clocks = processor;
                ready = long.MaxValue;
                return 0;
            }
        }

        uint tag = M68030CacheLines.Tag(address, (int)(_system >> 13) & 1);
        uint control = _cacheControl & (EnableInstructionCache | FreezeInstructionCache | InstructionBurst);
        bool burst = control == (EnableInstructionCache | InstructionBurst)
            && !isInhibited
            && _instructionCache.IsLineMissing(address, tag);

        bool good = TryReadLong(
            physical,
            ProgramSpace,
            locked: false,
            burst,
            out uint value,
            out bool cacheable,
            out bool bursts);

        ready = good ? _clocks : long.MaxValue;
        if (good && cacheable && !isInhibited && (control & ~InstructionBurst) == EnableInstructionCache)
        {
            _instructionCache.Fill(address, tag, value);
            if (bursts)
            {
                BurstLine(ref _instructionCache, address, physical, tag, ProgramSpace);
                _instructionBurstLine = address & ~15u;
                _instructionBurstEnd = _clocks;
            }
        }

        _busFree = _clocks;
        _clocks = processor;
        return value;
    }

    // Reads a whole longword, with as many cycles as the device's port takes. Counts their clocks.
    private bool TryReadLong(
        uint address,
        int space,
        bool locked,
        bool burst,
        out uint value,
        out bool cacheable,
        out bool bursts)
    {
        value = 0;
        cacheable = true;
        bursts = false;
        for (int offset = 0; offset < 4;)
        {
            M68030BusAccess access = M68030BusAccess.CreateUnchecked(space, 4 - offset, locked, burst);
            M68030BusResponse response = _bus.Read(address + (uint)offset, access, out uint data);
            _clocks += BusClocks + response.WaitClocks;
            if (response.Ending == BusEnding.BusError) { return false; }

            cacheable &= !response.IsCacheInhibited;
            if (response.Port == M68030PortSize.Long)
            {
                value = data;
                bursts = burst && response.IsBurst;
                return true;
            }

            int width = response.Port == M68030PortSize.Word ? 2 : 1;
            value |= data >> (32 - (width * 8)) << ((4 - width - offset) * 8);
            offset += width;
        }

        return true;
    }

    // The other three longwords of a burst, which wraps around within the line. A failure ends it, and takes no
    // exception (MC68030UM 6.1.3.2).
    private void BurstLine(ref M68030CacheLines cache, uint address, uint physical, uint tag, int space)
    {
        for (uint i = 4; i < 16; i += 4)
        {
            uint next = (address & ~15u) | ((address + i) & 12);
            M68030BusAccess access = M68030BusAccess.CreateUnchecked(space, size: 4, locked: false, burst: true);
            M68030BusResponse response = _bus.Read((physical & ~15u) | (next & 15), access, out uint value);
            _clocks += 1 + response.WaitClocks;
            if (response.Ending == BusEnding.BusError || response.IsCacheInhibited) { return; }

            cache.Fill(next, tag, value);
            if (!response.IsBurst) { return; }
        }
    }

    // Reads an operand of 1 to 4 bytes that isn't the one of an addressing mode. Its two clocks are in those charged,
    // and end now.
    private uint Read(uint address, int size) => Read(address, size, DataSpace, locked: false);

    private uint Read(uint address, int size, int space, bool locked)
    {
        if (_step < _replay)
        {
            // Read before a bus fault, so nothing to wait for.
            _usedBus = true;
            _waited = 0;
            return _log[_step++];
        }

        _usedBus = false;
        _waited = 0;
        uint value;
        if (_partialCount == 0 && size <= 4 - (int)(address & 3))
        {
            value = ReadPart(address, size, further: 0, space, locked, isSecond: false, spansLines: false);
        }
        else
        {
            value = ReadInParts(address, size, space, locked);
        }

        _log[_step++ & 15] = value;
        return value;
    }

    // Reads an operand that two longwords have parts of, or the rest of one that a bus fault interrupted. If both parts
    // take the bus, the second one's clocks aren't in those charged.
    private uint ReadInParts(uint address, int size, int space, bool locked)
    {
        bool isSecond = false;
        while (true)
        {
            uint start = address + (uint)_partialCount;
            int left = size - _partialCount;
            int part = Math.Min(left, 4 - (int)(start & 3));
            bool spansLines = part < left && ((start + (uint)part) & 15) == 0;
            uint value = ReadPart(start, part, left - part, space, locked, isSecond, spansLines);
            isSecond = _usedBus;
            if (_partialCount != 0) { value |= _partial << (part * 8); }
            if (part == left)
            {
                _partialCount = 0;
                return value;
            }

            _partial = value;
            _partialCount += part;
        }
    }

    // Reads the bytes of an operand that are in one longword, with some further bytes of it in the next.
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private uint ReadPart(uint address, int size, int further, int space, bool locked, bool isSecond, bool spansLines)
    {
        if ((_cacheControl & EnableDataCache) != 0 && !locked && space != 7)
        {
            uint tag = M68030CacheLines.Tag(address, space);
            if (_dataCache.TryRead(address, tag, out uint line))
            {
                if (_dataBurstEnd > _clocks) { WaitForBurst(address); }

                return Extract(line, address, size);
            }
        }

        return ReadFromBus(address, size, further, space, locked, isSecond, spansLines);
    }

    // What a burst brings after its first longword is there only when all of it is (6.1.3.2).
    private void WaitForBurst(uint address)
    {
        if ((address & ~15u) != _dataBurstLine) { return; }

        _usedBus = true;
        _waited += (int)(_dataBurstEnd - _clocks);
        _clocks = _dataBurstEnd;
    }

    // The bytes of a longword from an address on, at the bottom.
    private static uint Extract(uint line, uint address, int size) =>
        line << ((int)(address & 3) * 8) >> ((4 - size) * 8);

    private uint ReadFromBus(
        uint address,
        int size,
        int further,
        int space,
        bool locked,
        bool isSecond,
        bool spansLines)
    {
        _usedBus = true;
        if (isSecond) { _clocks += BusClocks; }

        // The cycle may have to wait for those before it.
        long late = _busFree - (_clocks - BusClocks);
        if (late > 0)
        {
            _clocks += late;
            _waited += (int)late;
        }

        uint physical = address;
        bool isInhibited = false;
        if (_translates && space != 7)
        {
            // The processor stops for a table search (9.5.2), so its clocks aren't among those of _waited.
            if (!TryTranslate(address, space, write: false, locked, out physical, out isInhibited))
            {
                _busFree = _clocks;
                DataFault(address, size + further, space, write: false, locked, value: 0);
            }
        }

        uint tag = M68030CacheLines.Tag(address, space);
        uint control = _cacheControl & (EnableDataCache | FreezeDataCache | DataBurst);
        bool caches = (control & ~DataBurst) == EnableDataCache && space != 7 && !isInhibited;

        // The first part of an operand in two lines asks for no burst (6.1.3.2).
        bool burst = caches
            && !locked
            && !spansLines
            && (control & DataBurst) != 0
            && _dataCache.IsLineMissing(address, tag);

        // The first cycle's two clocks are charged, and its waits and every further cycle count here.
        uint longword = 0;
        uint have = 0;
        uint offset = address & 3;
        uint wanted = Mask(offset, size);
        int remaining = size + further;
        long before = _clocks;
        _clocks -= BusClocks;
        while (true)
        {
            M68030BusAccess access = M68030BusAccess.CreateUnchecked(space, remaining, locked, burst);
            M68030BusResponse response = _bus.Read((physical & ~3u) | offset, access, out uint data);
            _clocks += BusClocks + response.WaitClocks;
            if (response.Ending == BusEnding.BusError)
            {
                // A cycle only for the cache takes no exception (6.1.3.1).
                if ((wanted & ~have) == 0) { break; }

                int got = (int)(offset - (address & 3));
                if (got != 0)
                {
                    uint first = _partialCount == 0 ? 0 : _partial << (got * 8);
                    _partial = first | Extract(longword, address, got);
                    _partialCount += got;
                }

                _busFree = _clocks;
                DataFault((address & ~3u) | offset, remaining, space, write: false, locked, value: 0);
            }

            caches &= !response.IsCacheInhibited;
            if (response.Port == M68030PortSize.Long)
            {
                longword = data;
                have = uint.MaxValue;
                if (caches)
                {
                    _dataCache.Fill(address, tag, longword);
                    if (burst && response.IsBurst)
                    {
                        // The operand is there already; the rest of the line comes as the processor goes on.
                        long now = _clocks;
                        BurstLine(ref _dataCache, address, physical, tag, space);
                        _busFree = _clocks;
                        _dataBurstLine = address & ~15u;
                        _dataBurstEnd = _clocks;
                        _clocks = now;
                        _waited += (int)(now - before);
                        return Extract(longword, address, size);
                    }
                }

                break;
            }

            uint width = response.Port == M68030PortSize.Word ? 2u : 1u;
            uint start = offset & ~(width - 1);
            uint mask = Mask(start, (int)width);
            longword |= data >> (int)(start * 8) & mask;
            have |= mask;
            uint missing = (caches ? uint.MaxValue : wanted) & ~have;
            if (missing == 0)
            {
                if (caches) { _dataCache.Fill(address, tag, longword); }
                break;
            }

            // The operand's other bytes, and then, for the cache, the longword's (figure 6-6).
            int beyond = 0;
            if ((wanted & ~have) != 0)
            {
                missing = wanted & ~have;
                beyond = further;
            }

            offset = (uint)BitOperations.LeadingZeroCount(missing) / 8;
            remaining = (BitOperations.PopCount(missing) / 8) + beyond;
        }

        _busFree = _clocks;
        _waited += (int)(_clocks - before);
        return Extract(longword, address, size);
    }

    // The bits that some bytes of a longword have.
    private static uint Mask(uint offset, int size) => uint.MaxValue << ((4 - size) * 8) >> (int)(offset * 8);

    // Writes an operand of 1 to 4 bytes. The processor doesn't wait for the cycle, but for the one before it to start,
    // as the bus controller holds one write (11.2.5.2). Its two clocks are in those charged, and end now.
    private void Write(uint address, uint value, int size) => Write(address, value, size, DataSpace, locked: false);

    private void Write(uint address, uint value, int size, int space, bool locked)
    {
        if (_step < _replay)
        {
            _step++;
            return;
        }

        // A bus fault may have interrupted it, with some bytes written.
        int done = _partialCount;
        while (true)
        {
            uint start = address + (uint)done;
            int left = size - done;
            int part = Math.Min(left, 4 - (int)(start & 3));
            WritePart(start, value, left, part, done, space, locked);
            done += part;
            if (part == left) { break; }
        }

        _partialCount = 0;
        _step++;
    }

    // Writes the bytes of an operand that are in one longword: the first of the value's low bytes that are left.
    private void WritePart(uint address, uint value, int left, int size, int done, int space, bool locked)
    {
        long processor = _clocks;
        if (_writeStart > processor - BusClocks) { processor = _writeStart + BusClocks; }

        long start = Math.Max(processor - BusClocks, _busFree);
        _writeStart = start;
        _clocks = start;
        uint physical = address;
        bool isInhibited = false;
        if (_translates && space != 7)
        {
            bool translated = TryTranslate(address, space, write: true, locked, out physical, out isInhibited);
            if (_clocks != start)
            {
                // The processor stops for a table search (9.5.2).
                _writeStart = _clocks;
                processor = Math.Max(processor, _clocks + BusClocks);
            }

            if (!translated)
            {
                _busFree = _clocks;
                _clocks = processor;
                _partialCount = done;
                DataFault(address, left, space, write: true, locked, value);
            }
        }

        if ((_cacheControl & EnableDataCache) != 0 && space != 7 && !isInhibited)
        {
            uint offset = address & 3;
            uint inPlace = value << ((4 - left) * 8) >> (int)(offset * 8);
            uint mask = Mask(offset, size);
            WriteCache(address, inPlace & mask, mask, space, aligned: size == 4);
        }

        int further = left - size;
        while (true)
        {
            M68030BusAccess access = M68030BusAccess.CreateUnchecked(space, left, locked);
            M68030BusResponse response = _bus.Write(physical, access, OnBus(value, address & 3, left));
            _clocks += BusClocks + response.WaitClocks;
            if (response.Ending == BusEnding.BusError)
            {
                _busFree = _clocks;
                _clocks = Math.Max(processor, _clocks);
                _partialCount = done;
                DataFault(address, left, space, write: true, locked, value);
            }

            int width = response.Port switch
            {
                M68030PortSize.Long => 4 - (int)(address & 3),
                M68030PortSize.Word => 2 - (int)(address & 1),
                _ => 1
            };

            if (width >= left - further) { break; }
            left -= width;
            done += width;
            address += (uint)width;
            physical += (uint)width;
        }

        _busFree = _clocks;
        _clocks = processor;
    }

    // The data bus for a write of a value's low bytes (table 7-5): at the address's place in a 32-bit, a 16-bit and an
    // 8-bit port at once.
    private static uint OnBus(uint value, uint offset, int size)
    {
        uint bytes = value << ((4 - size) * 8);
        switch (size)
        {
            case 4 when offset == 0:
                return value;
            case 1:
                return (value & 0xFF) * 0x0101_0101;
            case 2 when (offset & 1) == 0:
                return (value & 0xFFFF) * 0x0001_0001;
        }

        uint top = bytes >> 24;
        return offset switch
        {
            0 => bytes,
            1 => (top << 24) | (bytes >> 8),
            2 => (bytes & 0xFFFF_0000) | (bytes >> 16),
            _ => (top << 24) | (bytes >> 8 & 0xFF_0000) | (bytes >> 8 & 0xFF00) | top
        };
    }

    // What a write does to the data cache (6.1.2.1): a longword that is there changes, and with write allocation a
    // whole longword goes in, and any other write drops what it misses.
    private void WriteCache(uint address, uint value, uint mask, int space, bool aligned)
    {
        uint tag = M68030CacheLines.Tag(address, space);
        if (_dataCache.TryRead(address, tag, out _))
        {
            _dataCache.Update(address, value, mask);
        }
        else if ((_cacheControl & (WriteAllocate | FreezeDataCache)) == WriteAllocate)
        {
            if (aligned)
            {
                _dataCache.Fill(address, tag, value);
            }
            else
            {
                _dataCache.Clear(address);
            }
        }
    }

    // The write half of a read-modify-write.
    private void WriteLocked(uint address, uint value, int size) =>
        Write(address, value, size, DataSpace, locked: true);

    private void SetCacheControl(uint value)
    {
        if ((value & ClearInstructionCache) != 0) { _instructionCache.Clear(); }
        if ((value & ClearInstructionEntry) != 0) { _instructionCache.Clear(_cacheAddress); }
        if ((value & ClearDataCache) != 0) { _dataCache.Clear(); }
        if ((value & ClearDataEntry) != 0) { _dataCache.Clear(_cacheAddress); }
        _cacheRegister = value & CacheControlKept;
        UpdateCacheControl();
    }

    private void UpdateCacheControl() => _cacheControl = CachesDisabled
        ? _cacheRegister & ~(EnableInstructionCache | EnableDataCache | WriteAllocate)
        : _cacheRegister;
}
