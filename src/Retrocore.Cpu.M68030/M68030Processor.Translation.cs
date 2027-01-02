// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // The translation control register's bits (figure 9-36).
    private const uint EnableTranslation = 1u << 31;
    private const uint EnableSupervisorRoot = 1 << 25;
    private const uint FunctionCodeLookup = 1 << 24;
    private const uint TranslationControlKept = 0x83FF_FFFF;

    // A transparent translation register's (figure 9-37).
    private const uint EnableTransparent = 1 << 15;
    private const uint TransparentInhibit = 1 << 10;
    private const uint TransparentRead = 1 << 9;
    private const uint TransparentBoth = 1 << 8;
    private const uint TransparentKept = 0xFFFF_8777;

    // A root pointer's. The manual says that the others can't be changed (9.5.1.1).
    private const ulong RootPointerKept = 0xFFFF_0003_FFFF_FFF0;

    // The MMU status register's (figure 9-38).
    private const uint SearchBusError = 1 << 15;
    private const uint LimitViolation = 1 << 14;
    private const uint SupervisorOnly = 1 << 13;
    private const uint WriteProtected = 1 << 11;
    private const uint InvalidTranslation = 1 << 10;
    private const uint ModifiedPage = 1 << 9;
    private const uint TransparentAccess = 1 << 6;
    private const uint TranslationStatusKept = 0xEE47;

    // A descriptor's first longword (figures 9-10 to 9-14).
    private const uint DescriptorProtects = 1 << 2;
    private const uint DescriptorUsed = 1 << 3;
    private const uint DescriptorModified = 1 << 4;
    private const uint DescriptorInhibits = 1 << 6;
    private const uint DescriptorSupervisor = 1 << 8;

    private M68030TranslationCache _translations;
    private ulong _cpuRoot;
    private ulong _supervisorRoot;
    private uint _translationControl;
    private uint _transparent0;
    private uint _transparent1;
    private uint _translationStatus;

    // Whether any address can be translated, or matched by a transparent translation register.
    private bool _translates;

    private void SetTranslationControl(uint value)
    {
        _translationControl = value & TranslationControlKept;
        _translations.SetPageSize(Math.Max((int)(value >> 20) & 15, 8));
        SetTranslates();
    }

    // Takes the registers that a debugger sets. The translation cache stays as it is if none of them changes it.
    private void SetTranslation(ref readonly M68030Registers value)
    {
        uint control = IsConsistent(value.TranslationControl)
            ? value.TranslationControl
            : value.TranslationControl & ~EnableTranslation;

        ulong cpuRoot = value.CpuRootPointer & RootPointerKept;
        ulong supervisorRoot = value.SupervisorRootPointer & RootPointerKept;
        control &= TranslationControlKept;
        if (_cpuRoot != cpuRoot || _supervisorRoot != supervisorRoot || _translationControl != control)
        {
            _translations.Flush();
        }

        _cpuRoot = cpuRoot;
        _supervisorRoot = supervisorRoot;
        SetTranslationControl(control);
        SetTransparent(ref _transparent0, value.TransparentTranslation0);
        SetTransparent(ref _transparent1, value.TransparentTranslation1);
        _translationStatus = value.TranslationStatus & TranslationStatusKept;
    }

    private void SetTransparent(ref uint register, uint value)
    {
        register = value & TransparentKept;
        SetTranslates();
    }

    private void SetTranslates() => _translates = (_translationControl & EnableTranslation) != 0
        || ((_transparent0 | _transparent1) & EnableTransparent) != 0;

    // The page size has to be one that exists, and the fields have to use the whole address (9.7.2).
    private static bool IsConsistent(uint control)
    {
        if ((control & EnableTranslation) == 0) { return true; }

        uint pageSize = control >> 20 & 15;
        uint bits = pageSize + (control >> 16 & 15);
        for (uint fields = control << 16; fields >> 28 != 0; fields <<= 4) { bits += fields >> 28; }

        return pageSize >= 8 && bits == 32;
    }

    // Translates the address of a bus cycle (figure 9-8). A page that isn't in the translation cache takes a table
    // search first, whose clocks count here. Returns false for an access that takes the bus error exception.
    private bool TryTranslate(
        uint address,
        int space,
        bool write,
        bool locked,
        out uint physical,
        out bool isInhibited)
    {
        physical = address;
        isInhibited = false;
        if (((_transparent0 | _transparent1) & EnableTransparent) != 0)
        {
            bool first = IsTransparent(_transparent0, address, space, write, locked);
            bool second = IsTransparent(_transparent1, address, space, write, locked);
            if (first || second)
            {
                uint inhibit = (first ? _transparent0 : 0) | (second ? _transparent1 : 0);
                isInhibited = (inhibit & TransparentInhibit) != 0;
                return true;
            }
        }

        if ((_translationControl & EnableTranslation) == 0) { return true; }

        // The whole of a read-modify-write counts as a write.
        bool modifies = write || locked;
        while (true)
        {
            if (_translations.TryFind(address, space, out uint entry))
            {
                if ((entry & M68030TranslationCache.BusError) != 0) { return false; }

                if (modifies && (entry & M68030TranslationCache.WriteProtect) != 0) { return false; }

                if (!modifies || (entry & M68030TranslationCache.Modified) != 0)
                {
                    uint page = _translations.PageMask;
                    physical = (entry & page) | (address & ~page);
                    isInhibited = (entry & M68030TranslationCache.CacheInhibit) != 0;
                    return true;
                }
            }

            _clocks += LoadTranslation(address, space, modifies);
        }
    }

    private static bool IsTransparent(uint register, uint address, int space, bool write, bool locked) =>
        (register & EnableTransparent) != 0
            && ((address ^ register) >> 24 & ~(register >> 16)) == 0
            && (((uint)space ^ (register >> 4)) & ~register & 7) == 0
            && ((register & TransparentBoth) != 0 || (!locked && ((register & TransparentRead) != 0) != write));

    // Searches the tables for a page, and puts what they have in the translation cache. Returns the clocks.
    private int LoadTranslation(uint address, int space, bool write)
    {
        M68030TableSearch search = SearchTables(address, space, write, updates: true, levels: 7);
        uint entry = search.Physical & 0xFFFF_FF00;
        if ((search.Status & InvalidTranslation) != 0 || ((search.Status & SupervisorOnly) != 0 && (space & 4) == 0))
        {
            entry |= M68030TranslationCache.BusError;
        }

        if ((search.Status & WriteProtected) != 0) { entry |= M68030TranslationCache.WriteProtect; }

        // A write marks the entry also for a root pointer without tables, which has no descriptor to mark.
        bool isMarked = write && (search.Status & WriteProtected) == 0;
        if (isMarked || (search.Status & ModifiedPage) != 0) { entry |= M68030TranslationCache.Modified; }
        if (search.IsInhibited) { entry |= M68030TranslationCache.CacheInhibit; }
        _translations.Add(address, space, entry);
        return search.Clocks;
    }

    // Goes down the translation tree (figures 9-25 to 9-29), and marks what it finds as used and written unless it is a
    // PTEST. The clocks are those of the manual's program for them (11.7), with each cycle's own time.
    private M68030TableSearch SearchTables(uint address, int space, bool write, bool updates, int levels)
    {
        uint control = _translationControl;
        bool looksUpSpace = (control & FunctionCodeLookup) != 0;
        ulong root = (control & EnableSupervisorRoot) != 0 && (space & 4) != 0 ? _supervisorRoot : _cpuRoot;
        uint first = (uint)(root >> 32);
        uint table = (uint)root;
        bool isLimited = true;
        uint status = 0;
        uint descriptor = 0;
        int count = 0;

        // The first bus cycle's clocks up to the miss, and the overhead at both ends.
        int clocks = looksUpSpace ? 7 + 6 + 8 : 7 + 8 + 8;

        // The address bits that no index has taken yet, and the sizes of the indexes to come, from the top.
        int left = 32 - ((int)(control >> 16) & 15);
        uint rest = left == 32 ? address : address & ((1u << left) - 1);
        uint fields = control << 16;
        if ((first & 3) == 1)
        {
            // No tables: a fixed distance to the physical address.
            if (!IsWithin(first, NextIndex(rest, left, fields))) { status = LimitViolation | InvalidTranslation; }

            return new(address + table, status, IsInhibited: false, Descriptor: 0, clocks);
        }

        while (true)
        {
            uint index;
            bool isLast;
            if (looksUpSpace)
            {
                index = (uint)space;
                looksUpSpace = false;
                isLast = false;
            }
            else
            {
                index = NextIndex(rest, left, fields);
                if (isLimited && !IsWithin(first, index))
                {
                    status |= LimitViolation | InvalidTranslation;
                    break;
                }

                left = Math.Max(left - (int)(fields >> 28), 0);
                rest &= (uint)((1ul << left) - 1);
                fields <<= 4;
                isLast = fields >> 28 == 0;
            }

            bool isLong = (first & 3) == 3;
            uint place = (table & 0xFFFF_FFF0) + (index * (isLong ? 8u : 4u));
            bool isRead = TryReadDescriptor(
                place,
                isLong,
                out first,
                out table,
                out int firstClocks,
                out int secondClocks);

            clocks += isLong ? 6 + firstClocks + Math.Max(secondClocks - 4, 0) : 3 + firstClocks;
            if (!isRead)
            {
                status |= SearchBusError | InvalidTranslation;
                break;
            }

            descriptor = place;
            count++;
            if ((first & 3) == 0)
            {
                status |= InvalidTranslation;
                break;
            }

            if ((first & 3) != 1 && isLast)
            {
                if (count == levels) { break; }

                // It points to the page's descriptor.
                isLong = (first & 3) == 3;
                place = table & 0xFFFF_FFFC;
                isRead = TryReadDescriptor(place, isLong, out first, out table, out firstClocks, out secondClocks);
                clocks += (isLong ? 2 : 3) + firstClocks + secondClocks;
                if (!isRead)
                {
                    status |= SearchBusError | InvalidTranslation;
                    break;
                }

                descriptor = place;
                count++;
                if ((first & 3) != 1)
                {
                    status |= InvalidTranslation;
                    break;
                }
            }
            else if ((first & 3) == 1 && isLong)
            {
                clocks -= 2;
            }

            bool isPage = (first & 3) == 1;
            bool isBarred = (status & SupervisorOnly) != 0 && (space & 4) == 0;
            if ((first & DescriptorProtects) != 0) { status |= WriteProtected; }
            if (isLong && (first & DescriptorSupervisor) != 0) { status |= SupervisorOnly; }

            if (updates && !isBarred)
            {
                uint updated = first | DescriptorUsed;
                if (isPage
                    && write
                    && (status & WriteProtected) == 0
                    && ((status & SupervisorOnly) == 0 || (space & 4) != 0))
                {
                    updated |= DescriptorModified;
                }

                if (updated != first)
                {
                    bool isWritten = TryWriteDescriptor(place, updated, out int writeClocks);
                    clocks += (isPage ? 2 : 4) + Math.Max(writeClocks - 3, 0);
                    if (!isWritten)
                    {
                        status |= SearchBusError | InvalidTranslation;
                        break;
                    }

                    first = updated;
                }
            }

            if (isPage)
            {
                if ((first & DescriptorModified) != 0) { status |= ModifiedPage; }

                // One that comes before the last table is for all of the pages under it.
                // The address bits that the page size leaves unused don't count (9.5.1.1).
                uint physical = table & _translations.PageMask;
                if (!isLast)
                {
                    clocks += 3;
                    if (isLong && !IsWithin(first, NextIndex(rest, left, fields)))
                    {
                        status |= LimitViolation | InvalidTranslation;
                    }

                    physical += rest;
                }

                bool isInhibited = (first & DescriptorInhibits) != 0;
                return new(physical, status | (uint)count, isInhibited, descriptor, clocks);
            }

            if (count == levels) { break; }

            isLimited = isLong;
        }

        return new(Physical: 0, status | (uint)count, IsInhibited: false, descriptor, clocks);
    }

    private static uint NextIndex(uint rest, int left, uint fields)
    {
        int width = (int)(fields >> 28);
        return width == 0 || width > left ? 0 : rest >> (left - width);
    }

    // Whether an index is in the range that a long descriptor or a root pointer gives.
    private static bool IsWithin(uint limits, uint index)
    {
        uint limit = limits >> 16 & 0x7FFF;
        return (int)limits < 0 ? index >= limit : index <= limit;
    }

    // Reads a descriptor: what it points to is its second longword, or its only one.
    private bool TryReadDescriptor(
        uint address,
        bool isLong,
        out uint first,
        out uint target,
        out int firstClocks,
        out int secondClocks)
    {
        secondClocks = 0;
        if (!TryReadTable(address, out first, out firstClocks))
        {
            target = 0;
            return false;
        }

        if (isLong) { return TryReadTable(address + 4, out target, out secondClocks); }

        target = first;
        return true;
    }

    // The bus cycles of a table search are parts of one read-modify-write in supervisor data space (7.3.3).
    private bool TryReadTable(uint address, out uint value, out int clocks)
    {
        long before = _clocks;
        bool good = TryReadLong(address, SupervisorData, locked: true, burst: false, out value, out _, out _);
        clocks = (int)(_clocks - before);
        _clocks = before;
        return good;
    }

    private bool TryWriteDescriptor(uint address, uint value, out int clocks)
    {
        clocks = 0;
        for (int left = 4; left > 0;)
        {
            uint offset = 4 - (uint)left;
            M68030BusAccess access = M68030BusAccess.CreateUnchecked(SupervisorData, left, locked: true);
            M68030BusResponse response = _bus.Write(address + offset, access, OnBus(value, offset, left));
            clocks += BusClocks + response.WaitClocks;
            if (response.Ending == BusEnding.BusError) { return false; }

            left -= 4 >> (int)response.Port;
        }

        return true;
    }

    // The instructions of coprocessor 0, which is the memory management unit. The 68030 doesn't have all of the
    // 68851's, and takes the F-line exception for the others.
    private void ExecuteTranslation(uint opcode)
    {
        if ((opcode >> 9 & 7) != 0)
        {
            TakeUnimplemented(LineFVector);
            return;
        }

        if (!IsPrivileged()) { return; }

        bool hasAddress = ((opcode >> 3) & 7) is 2 or 5 or 6 || (opcode & 0x3F) is 0x38 or 0x39;
        bool isDone = false;
        if ((opcode & 0x1C0) == 0)
        {
            uint extension = FetchWord();
            isDone = (extension >> 13) switch
            {
                0 or 2 or 3 => hasAddress && MoveTranslation(opcode, extension),
                1 => FlushOrLoadTranslation(opcode, extension, hasAddress),
                4 => hasAddress && TestTranslation(opcode, extension),
                _ => false
            };
        }

        if (!isDone) { TakeUnimplemented(LineFVector); }
    }

    private uint TranslationAddress(uint opcode, int operationHead) =>
        CalculateAddress(opcode, size: 4, M68030AddressTiming.Translate, operationHead);

    // The next instructions come again, by the new translation.
    private bool RefillTranslated()
    {
        Jump(_pc);
        return true;
    }

    // The function code that an instruction names: a number, a data register, SFC or DFC. Or -1.
    private int NamedSpace(uint extension) => (extension & 0x1F) switch
    {
        0 => (int)_sourceFunctionCode,
        1 => (int)_destinationFunctionCode,
        >= 16 and < 24 => (int)extension & 7,
        >= 8 and < 16 => (int)_registers[(int)extension & 7] & 7,
        _ => -1
    };

    // PMOVE. Returns false for a register or bits that it doesn't have.
    private bool MoveTranslation(uint opcode, uint extension)
    {
        uint name = extension >> 10;
        bool reads = (extension & 0x200) != 0;
        bool keepsTranslations = (extension & 0x100) != 0;
        if ((extension & 0xFF) != 0
            || name is not (2 or 3 or 0x10 or 0x12 or 0x13 or 0x18)
            || (keepsTranslations && (reads || name == 0x18)))
        {
            return false;
        }

        uint address = TranslationAddress(opcode, operationHead: reads && name is (0x10 or 0x18) ? 2 : 0);
        if (reads)
        {
            StoreTranslationRegister(name, address);
            return true;
        }

        if (name == 0x18)
        {
            Charge(0, 0, 6);
            _translationStatus = Read(address, size: 2) & TranslationStatusKept;
            return true;
        }

        bool isValid = true;
        int invalidClocks = 0;
        if (name is 0x12 or 0x13)
        {
            // The table has a line for a root pointer that isn't valid, with the exception's cycles.
            Charge(0, 0, 12 - BusClocks);
            uint high = Read(address, size: 4);
            _clocks += BusClocks;
            ulong value = (((ulong)high << 32) | Read(address + 4, size: 4)) & RootPointerKept;
            if (name == 0x12) { _supervisorRoot = value; } else { _cpuRoot = value; }
            isValid = (high & 3) != 0;
            invalidClocks = 28 - 12 - FrameClocks(6);
        }
        else if (name == 0x10)
        {
            Charge(0, 0, 14);
            uint value = Read(address, size: 4);
            isValid = IsConsistent(value);
            bool isOn = (value & EnableTranslation) != 0;
            SetTranslationControl(isValid ? value : value & ~EnableTranslation);

            // With translation on, the checks take more.
            if (isValid && isOn) { Charge(0, 0, 38 - 14); }
            invalidClocks = 56 - 14 - FrameClocks(6);
        }
        else
        {
            Charge(0, 0, 12);
            uint value = Read(address, size: 4);
            SetTransparent(ref name == 2 ? ref _transparent0 : ref _transparent1, value);
        }

        if (!keepsTranslations) { _translations.Flush(); }

        if (isValid) { return RefillTranslated(); }

        Charge(0, 0, invalidClocks);
        TakeException(TranslationErrorVector, _pc, format: 2);
        return true;
    }

    private void StoreTranslationRegister(uint name, uint address)
    {
        // A bus error's handler can change the registers, as PTEST does, and the value stays what it was.
        switch (name)
        {
            case 0x12:
            case 0x13:
                ulong root = name == 0x12 ? _supervisorRoot : _cpuRoot;
                Charge(0, 0, 4 - BusClocks);
                uint high = Remember((uint)(root >> 32));
                uint low = Remember((uint)root);
                Write(address, high, size: 4);
                _clocks += BusClocks;
                Write(address + 4, low, size: 4);
                break;
            case 0x10:
                Charge(2, 0, 4);
                Write(address, Remember(_translationControl), size: 4);
                break;
            case 0x18:
                Charge(2, 0, 4);
                Write(address, Remember(_translationStatus), size: 2);
                break;
            default:
                Charge(0, 0, 8);
                Write(address, Remember(name == 2 ? _transparent0 : _transparent1), size: 4);
                break;
        }
    }

    // PFLUSHA, PFLUSH and PLOAD.
    private bool FlushOrLoadTranslation(uint opcode, uint extension, bool hasAddress)
    {
        if (extension == 0x2400 && (opcode & 0x3F) == 0)
        {
            Charge(0, 0, 12);
            _translations.Flush();
            return RefillTranslated();
        }

        int space = NamedSpace(extension);
        if (space < 0) { return false; }

        int more = (extension & 0x1F) <= 1 ? 4 : 0;
        int mask = (int)(extension >> 5) & 7;
        switch (extension >> 8 & 0x1F)
        {
            case 0x10 when (opcode & 0x3F) == 0:
                Charge(0, 0, 16 + more);
                _translations.Flush(space, mask);
                return RefillTranslated();
            case 0x18 when hasAddress:
                uint address = TranslationAddress(opcode, operationHead: 0);
                Charge(0, 0, 16 + more);
                _translations.Flush(address, space, mask);
                return RefillTranslated();
            case 0 or 2 when hasAddress && mask == 0:
                address = TranslationAddress(opcode, operationHead: 0);
                Charge(0, 0, 8 + more);
                WaitForBus();
                _clocks += LoadTranslation(address, space, write: (extension & 0x200) == 0);
                _busFree = _clocks;
                return RefillTranslated();
            default:
                return false;
        }
    }

    // A table search starts when the bus has done what it was given.
    private void WaitForBus() => _clocks = Math.Max(_clocks, _busFree);

    // PTEST.
    private bool TestTranslation(uint opcode, uint extension)
    {
        int levels = (int)(extension >> 10) & 7;
        bool keepsAddress = (extension & 0x100) != 0;
        int register = (int)(extension >> 5) & 7;
        int space = NamedSpace(extension);
        if (space < 0 || (keepsAddress ? levels == 0 : register != 0)) { return false; }

        bool write = (extension & 0x200) == 0;
        uint address = TranslationAddress(opcode, operationHead: 0);
        if (levels == 0)
        {
            Charge(0, 0, 22);
            _translationStatus = TestTranslationCache(address, space, write);
            return true;
        }

        // The manual gives only the longest time, 88 clocks for six tables. That is 21 more than a search of them for
        // another instruction takes, and here every PTEST takes the 21.
        Charge(0, 0, 21);
        WaitForBus();
        M68030TableSearch search = SearchTables(address, space, write, updates: false, levels);
        _clocks += search.Clocks;
        _busFree = _clocks;
        _translationStatus = search.Status;
        if ((space & 4) != 0) { _translationStatus &= ~SupervisorOnly; }
        if (keepsAddress) { _registers[8 + register] = search.Descriptor; }
        return true;
    }

    // What the translation cache has for an address (table 9-3).
    private uint TestTranslationCache(uint address, int space, bool write)
    {
        if (IsTransparent(_transparent0, address, space, write, locked: false)
            || IsTransparent(_transparent1, address, space, write, locked: false))
        {
            return TransparentAccess;
        }

        if (!_translations.TryPeek(address, space, out uint entry)) { return InvalidTranslation; }

        uint status = (entry & M68030TranslationCache.BusError) != 0 ? SearchBusError | InvalidTranslation : 0;
        if ((entry & M68030TranslationCache.WriteProtect) != 0) { status |= WriteProtected; }
        if ((entry & M68030TranslationCache.Modified) != 0) { status |= ModifiedPage; }
        return status;
    }
}
