// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using Retrocore.Media;

namespace Retrocore.Debug;

/// <summary>
///  Skips the physical transfer and decoding of standard sectors on the private Pascal tools disk in .D2.
/// </summary>
/// <remarks>
///  SOS still selects, spins up, and seeks the disk, restores interrupts, and does its block bookkeeping.
///  The shortcut does not replay rotation, intermediate interrupts, or the decoder's scratch writes.
/// </remarks>
internal sealed class Apple3PascalReadSkip
{
    private const int Drive = 2;
    private const int SectorSize = 256;
    private const int TrackSize = 16 * SectorSize;
    private const byte Volume = 254;
    private const string Sos13KernelHash = "6A8593274AF167B2BFD48CE556C907F5E30C0749EB1221BEE0970B3E19CB2F2D";
    private const string Pascal10KernelHash = "8FC5D966835AD1E1E08F9C9D4EC2B027401C5B7370BC74EBC81B92AB12A9A196";
    private const string BootHash = "370BE5F0C1B57B606D6C7312F99E5F6064BF405B22430AB53D9BEC9BCC0F7520";
    private const string SequencerHash = "E5E30615040567C1E7A2D21599681F8DAC820EDBDCDA177B816A64D74B3A12F2";

    private readonly Apple3Machine _machine;
    private readonly byte[] _image;
    private readonly WozDisk _disk;
    private readonly int _mount;
    private readonly long _version;
    private readonly ushort _boundary;
    private readonly ushort _continuation;
    private readonly ushort _firstSectorReturn;
    private readonly ushort _secondSectorReturn;
    private readonly ushort _decoder;
    private readonly ushort _decoderReturn;
    private readonly ushort _decoderTail;
    private readonly byte[] _instructions;
    private int _pendingOffset = -1;
    private int _pendingStackPage;
    private byte _pendingStack;

    private Apple3PascalReadSkip(
        Apple3Machine machine,
        byte[] image,
        WozDisk disk,
        ushort boundary,
        ushort continuation,
        ushort firstSectorReturn,
        ushort secondSectorReturn,
        ushort decoder,
        ushort decoderReturn,
        ushort decoderTail,
        byte[] instructions)
    {
        _machine = machine;
        _image = image;
        _disk = disk;
        _mount = machine.Drives[Drive - 1].MountGeneration;
        _version = disk.Version;
        _boundary = boundary;
        _continuation = continuation;
        _firstSectorReturn = firstSectorReturn;
        _secondSectorReturn = secondSectorReturn;
        _decoder = decoder;
        _decoderReturn = decoderReturn;
        _decoderTail = decoderTail;
        _instructions = instructions;
    }

    /// <summary>
    ///  Gets the number of sectors for which both transfer and decoding were skipped.
    /// </summary>
    internal int SectorsRead { get; private set; }

    /// <summary>
    ///  Prepares a shortcut for the verified firmware and an owned image that was converted and mounted in .D2.
    /// </summary>
    /// <param name="machine">The private compiler machine.</param>
    /// <param name="system">The boot disk image.</param>
    /// <param name="image">The owned .D2 DOS-order sector image supplied to the converter.</param>
    /// <param name="boot">The installed boot ROM.</param>
    /// <param name="sequencer">The installed sequencer ROM.</param>
    /// <param name="sources">The Apple III SDK source directory.</param>
    /// <returns>The prepared shortcut, or null for a machine or image outside its scope.</returns>
    internal static Apple3PascalReadSkip? Prepare(
        Apple3Machine machine,
        byte[] system,
        byte[] image,
        AssemblyResult boot,
        byte[] sequencer,
        string sources)
    {
        if (image.Length != 35 * TrackSize
            || machine.Bus.Disk.MediaIn(Drive) is not { IsDirty: false } disk
            || !Matches(boot.Sections[0].Bytes.Span, BootHash)
            || !Matches(sequencer, SequencerHash))
        {
            return null;
        }

        SosVolume volume = SosVolume.Read(system, proDosOrder: false);
        if (!volume.Files.Any(file => file.Name == "SOS.KERNEL")) { return null; }
        byte[] kernel = volume.ReadFile("SOS.KERNEL");
        string kernelHash = Convert.ToHexString(SHA256.HashData(kernel));
        if (kernelHash is not (Sos13KernelHash or Pascal10KernelHash)) { return null; }
        var sdk = Apple3SdkModules.AssembleSosKernel(Path.Join(sources, "Sos", "SosKernel.asm"));

        int Address(string name) => (int)sdk.Symbols[$"DISK3::{name}"];
        int driverStart = (int)sdk.Symbols["ORGDISK3"];
        int driverOffset = (int)sdk.Symbols["BLADISK3"] - Apple3SdkModules.SosKernelOrigin;
        int driverCodeLength = Address("PREVUNIT") - driverStart;
        ReadOnlySpan<byte> expectedKernel = sdk.Sections[0].Bytes.Span;
        // The 1.0 fixture has the same driver code and addresses, but different initial workspace bytes.
        if (kernel.Length != expectedKernel.Length
            || !kernel.AsSpan(driverOffset, driverCodeLength).SequenceEqual(expectedKernel.Slice(driverOffset, driverCodeLength)))
        {
            return null;
        }

        int offset = driverOffset - driverStart;
        int boundary = FindCall(kernel, offset, Address("FINDIT"), Address("SIOWRITE"), Address("FINDSECT"));
        int continuation = FindCall(kernel, offset, boundary + 3, Address("SIOWRITE"), Address("READ")) + 3;
        int first = FindCall(kernel, offset, Address("READREQ2"), Address("READOK"), Address("SECTORIO")) + 3;
        int second = FindCall(kernel, offset, first, Address("READOK"), Address("SECTORIO")) + 3;
        int decoderReturn = FindCall(kernel, offset, continuation, Address("SIOWRITE"), Address("POSTNIB")) + 3;
        ushort decoder = (ushort)boot.Symbols["POSTNIB16"];
        ushort decoderTail = (ushort)(boot.Symbols["SET1MEG"] - 1); // The decoder's final CLC, then the real speed restore and RTS.
        return new(
            machine, image, disk, (ushort)boundary, (ushort)continuation, (ushort)first, (ushort)second,
            decoder, (ushort)decoderReturn, decoderTail,
            kernel.AsSpan(boundary + offset, decoderReturn - boundary).ToArray());
    }

    /// <summary>
    ///  Steps the machine, offering the shortcut at the driver's sector-search call.
    /// </summary>
    /// <param name="duration">Guest time to run.</param>
    internal void Run(TimeSpan duration)
    {
        long end = _machine.Time + (long)(duration.Ticks * 1_431.8181);
        var cpu = _machine.Processor;
        while (_machine.Time < end)
        {
            if (cpu.IsInstructionBoundary)
            {
                ushort pc = cpu.Registers.ProgramCounter;
                if (pc == _boundary)
                {
                    _pendingOffset = -1;
                    TryRead();
                }
                else if (_pendingOffset >= 0 && pc == _decoder)
                {
                    TryDecode();
                }
            }

            _machine.StepCycle();
        }
    }

    private void TryRead()
    {
        Apple3Bus bus = _machine.Bus;
        var cpu = _machine.Processor;
        if (bus.ZeroPage != 0x18
            || bus.ReadArea(_boundary) != Apple3MemoryArea.SystemBank
            || !bus.IsSlow
            || bus.InterruptRequested
            || cpu.Signals != ProcessorSignals.None
            || bus.Peek(0xC0) != 0
            || bus.Peek(0xC1) != Drive - 1
            || bus.Disk.WriteMode
            || !SameDisk(bus))
        {
            return;
        }

        var registers = cpu.Registers;
        Span<byte> ram = bus.Ram;
        Span<byte> stack = ram.Slice(bus.StackOffset, 256);
        int caller = ReturnAddress(stack, registers.StackPointer);
        if ((caller != _firstSectorReturn && caller != _secondSectorReturn)
            || !ram.Slice(bus.RamOffset(_boundary), _instructions.Length).SequenceEqual(_instructions))
        {
            return;
        }

        int track = bus.Peek(0xD4);
        int sector = bus.Peek(0xD5);
        var head = bus.Disk.State(Drive);
        if (track >= 35 || sector >= 16 || !head.Motor || head.QuarterTrack != track * 4) { return; }

        int offset = SectorOffset(track, sector);
        Span<byte> encoded = stackalloc byte[343];
        SectorDiskConverter.EncodeSector(_image.AsSpan(offset, SectorSize), encoded);
        // Keep READ16's nibbles for the real decoder if the destination or continuation fails the second guard.
        encoded[..86].Reverse();
        encoded[..86].CopyTo(ram[bus.RamOffset(0x0302)..]);
        encoded.Slice(86, SectorSize).CopyTo(ram[bus.RamOffset(0x0200)..]);
        Span<byte> zero = ram.Slice(bus.RamOffset(0), 256);
        zero[0x96] = encoded[342];
        zero[0x97] = (byte)(Volume ^ track ^ sector);
        zero[0x98] = (byte)sector;
        zero[0x99] = (byte)track;
        zero[0x9A] = 0; // FINDGOOD clears the volume byte, shared with the motor's timer.
        zero[0xD6] = 48;
        zero[0xDC] >>= 1;
        registers.Accumulator = 0xAA;
        registers.X = 0x60;
        registers.Y = 0;
        registers.Status = ReadReturnStatus(registers.Status, zero[0x8B], zero[0x8F]);
        registers.ProgramCounter = _continuation;
        cpu.Registers = registers;
        _pendingOffset = offset;
        _pendingStackPage = bus.StackOffset;
        _pendingStack = unchecked((byte)(registers.StackPointer - 2));
    }

    /// <summary>
    ///  Gets the CPU status at the successful ROM read's return to SOS.
    /// </summary>
    /// <param name="status">The status before the read.</param>
    /// <param name="interruptMask">The ROM's IMASK byte.</param>
    /// <param name="serviceCount">The ROM's SRVCNT byte (SOS's INTRTRY).</param>
    /// <returns>The status the skipped ROM code leaves.</returns>
    internal static StatusRegister ReadReturnStatus(StatusRegister status, byte interruptMask, byte serviceCount)
    {
        const StatusRegister BitFlags = StatusRegister.Negative | StatusRegister.Zero | StatusRegister.Overflow;
        const StatusRegister ReadFlags = BitFlags | StatusRegister.Carry | StatusRegister.IRQBDisable;
        // CHKINT enables IRQs if the caller allowed them or the retry budget ran out.
        bool callerMasked = (interruptMask & 0x80) != 0;
        byte tested = callerMasked ? serviceCount : interruptMask;
        StatusRegister flags = (StatusRegister)(tested & 0xC0);
        if ((tested & 0xAA) == 0) { flags |= StatusRegister.Zero; }
        if (callerMasked && (serviceCount & 0x80) == 0) { flags |= StatusRegister.IRQBDisable; }
        return (status & ~ReadFlags) | flags;
    }

    private void TryDecode()
    {
        Apple3Bus bus = _machine.Bus;
        var cpu = _machine.Processor;
        var registers = cpu.Registers;
        Span<byte> ram = bus.Ram;
        if (registers.StackPointer != _pendingStack
            || bus.StackOffset != _pendingStackPage
            || ReturnAddress(ram.Slice(bus.StackOffset, SectorSize), registers.StackPointer) != _decoderReturn)
        {
            return;
        }

        int offset = _pendingOffset;
        _pendingOffset = -1;
        if (bus.ZeroPage != 0x18
            || bus.ReadArea(_decoder) != Apple3MemoryArea.Rom
            || bus.InterruptRequested
            || cpu.Signals != ProcessorSignals.None
            || bus.Peek(0xC0) != 0
            || bus.Peek(0xC1) != Drive - 1
            || bus.Peek(0xD5) >= 16
            || SectorOffset(bus.Peek(0xD4), bus.Peek(0xD5)) != offset
            || !SameDisk(bus)
            || BufferOffset(bus) is not int destination)
        {
            return;
        }

        _image.AsSpan(offset, SectorSize).CopyTo(ram[destination..]);
        registers.X = 2; // The last byte uses entry 2 of the ROM's descending 86-byte index.
        registers.Y = 0;
        registers.ProgramCounter = _decoderTail;
        cpu.Registers = registers;
        SectorsRead++;
    }

    /// <summary>
    ///  Maps the decoder's 256-byte destination if it is contiguous RAM and does not alias SOS scratch space.
    /// </summary>
    /// <param name="bus">The Apple III bus at the decoder's entry.</param>
    /// <returns>The physical RAM offset, or null when the ROM decoder must handle the destination.</returns>
    internal static int? BufferOffset(Apple3Bus bus)
    {
        // STA ($9B),Y sees the X-byte for the high pointer byte, in SOS's extension page.
        int address = bus.Peek(0x9B) | (bus.Peek(0x9C) << 8);
        byte extension = bus.Peek(0x149C);
        bool extended = (extension & 0x80) != 0;
        if (address < (extended ? 0x0100 : 0x0400) || address + SectorSize > 0xB800) { return null; }

        int Offset(ushort at) => extended ? bus.ExtendedOffset(extension, at) : bus.RamOffset(at);
        int first = Offset((ushort)address);
        int last = Offset((ushort)(address + SectorSize - 1));
        // Low logical addresses are admissible only when the X-byte maps them away from system scratch RAM.
        bool lowSystemRam = address < 0x0400 && last >= bus.Ram.Length - 0x8000;
        if (last != first + SectorSize - 1
            || lowSystemRam
            || Overlaps(bus.StackOffset)
            || Overlaps(bus.RamOffset(0))
            || Overlaps(bus.RamOffset(0x1400)))
        {
            return null;
        }

        return first;

        bool Overlaps(int page) => first < page + SectorSize && last >= page;
    }

    private bool SameDisk(Apple3Bus bus)
    {
        return ReferenceEquals(bus.Disk.MediaIn(Drive), _disk)
            && _disk.Version == _version
            && !_disk.IsDirty
            && _machine.Drives[Drive - 1].MountGeneration == _mount;
    }

    private static int SectorOffset(int track, int sector) =>
        track * TrackSize + (sector == 15 ? 15 : sector * 7 % 15) * SectorSize;

    private static int ReturnAddress(ReadOnlySpan<byte> stack, byte sp) =>
        (stack[(sp + 1) & 255] | (stack[(sp + 2) & 255] << 8)) + 1;

    private static bool Matches(ReadOnlySpan<byte> bytes, string hash) => Convert.ToHexString(SHA256.HashData(bytes)) == hash;

    private static int FindCall(byte[] kernel, int offset, int start, int end, int target)
    {
        for (int pc = start; pc + 2 < end; pc++)
        {
            int i = pc + offset;
            if (kernel[i] == 0x20 && kernel[i + 1] == (byte)target && kernel[i + 2] == (byte)(target >> 8))
            {
                return pc;
            }
        }

        throw new InvalidDataException($"The verified SOS kernel has no JSR to ${target:X4} in ${start:X4}-${end:X4}.");
    }
}
