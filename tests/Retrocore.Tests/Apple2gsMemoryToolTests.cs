// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Apple2gs;
using static Retrocore.Tests.Apple2gsSlotFirmwareTests;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's Memory Manager, tool set 2 of its Toolbox, called as a program does.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs and firmware (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsMemoryToolTests
{
    // The functions.
    private const byte NewHandle = 0x09, ReAllocHandle = 0x0A, RestoreHandle = 0x0B, DisposeHandle = 0x10;
    private const byte DisposeAll = 0x11, PurgeHandle = 0x12, PurgeAll = 0x13, GetHandleSize = 0x18, SetHandleSize = 0x19;
    private const byte FindHandle = 0x1A, FreeMem = 0x1B, MaxBlock = 0x1C, TotalMem = 0x1D, CheckHandle = 0x1E;
    private const byte CompactMem = 0x1F, HLock = 0x20, HLockAll = 0x21, HUnlock = 0x22, HUnlockAll = 0x23;
    private const byte SetPurge = 0x24, SetPurgeAll = 0x25, PtrToHand = 0x28, HandToPtr = 0x29, HandToHand = 0x2A;
    private const byte BlockMove = 0x2B;

    // The functions that ROM 03 added.
    private const byte AddToOutOfMemoryQueue = 0x0C, RemoveFromOutOfMemoryQueue = 0x0D, RealFreeMem = 0x2F;

    // The attributes of a block.
    private const ushort Locked = 0x8000, Fixed = 0x4000, Purge1 = 0x0100, Purge3 = 0x0300, NoCross = 0x0010;
    private const ushort NoSpecial = 0x0008, Page = 0x0004, FixedAddress = 0x0002, FixedBank = 0x0001;

    // The errors.
    private const ushort NoRoom = 0x0201, Empty = 0x0202, NotEmpty = 0x0203, LockError = 0x0204, PurgeError = 0x0205;
    private const ushort BadHandle = 0x0206, BadOwner = 0x0207, BadAttributes = 0x0208;
    private const ushort NotInQueue = 0x0380, BadHeader = 0x0381;

    // An owner of a program's type, and the same with an auxiliary number.
    private const ushort Owner = 0x1077, OwnerPart = 0x1277;

    private const ushort Buffer = 0x2000, Error = 0x2100, Result = 0x2102;

    /// <summary>
    ///  A block has a handle, which leads to it, until it is disposed of. The memory counts add up.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void BlockHasAHandle(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);
        uint free = Get(machine, FreeMem);
        Get(machine, TotalMem).Should().Be(version == Apple2gsRomVersion.Rom03 ? 0x22_0000u : 0x14_0000u);
        Get(machine, MaxBlock).Should().BeInRange(0x1_0000, free);

        uint handle = Make(machine, 0x1234, Owner, attributes: 0);
        Get(machine, FreeMem).Should().Be(free - 0x1234);
        Get(machine, GetHandleSize, Long(handle)).Should().Be(0x1234);
        uint address = Address(machine, handle);
        Get(machine, FindHandle, Long(address)).Should().Be(handle);
        Get(machine, FindHandle, Long(address + 0x1233)).Should().Be(handle);
        Call(machine, CheckHandle, Long(handle)).Should().Be(0);

        Call(machine, DisposeHandle, Long(handle)).Should().Be(0);

        // The free handle is still a valid one, but it is empty. An address inside it is not a handle.
        Address(machine, handle).Should().Be(0);
        Call(machine, CheckHandle, Long(handle)).Should().Be(0);
        Call(machine, CheckHandle, Long(handle + 4)).Should().Be(BadHandle);
        Get(machine, FreeMem).Should().Be(free);
        TryMake(machine, 0x10, owner: 0, attributes: 0, address: 0).Error.Should().Be(BadOwner);
    }

    /// <summary>
    ///  The attributes choose a block's place.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void AttributesChooseThePlace(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);

        // A block that can move is above one that cannot.
        uint movable = Address(machine, Make(machine, 0x1001, Owner, attributes: 0));
        uint stays = Address(machine, Make(machine, 0x1001, Owner, Fixed));
        stays.Should().BeLessThan(movable);

        (Address(machine, Make(machine, 0x101, Owner, Page)) & 0xFF).Should().Be(0);
        (Address(machine, Make(machine, 0x101, Owner, Fixed | Page)) & 0xFF).Should().Be(0);
        Address(machine, Make(machine, 0x100, Owner, FixedAddress, address: 0xE1_4000)).Should().Be(0xE1_4000);
        (Address(machine, Make(machine, 0x100, Owner, FixedBank, address: 0xE0_0000)) >> 16).Should().Be(0xE0);

        // No other block can have the same address.
        TryMake(machine, 0x100, Owner, FixedAddress, address: 0xE1_4080).Error.Should().Be(NoRoom);

        // Banks 0 and 1 and the screens in banks $E0 and $E1 are not for a block that says so.
        uint noSpecial = Address(machine, Make(machine, 0x100, Owner, Fixed | NoSpecial));
        (noSpecial >> 16).Should().BeInRange(0x02, 0x7F);

        // With an address there the block comes after the screens instead, without an error.
        Address(machine, Make(machine, 0x100, Owner, FixedAddress | NoSpecial, address: 0xE1_5000)).Should().Be(0xE1_A000);

        // The second block of $C000 bytes would go over the end of the bank that the first is in.
        uint first = Address(machine, Make(machine, 0xC000, Owner, Fixed));
        uint oneBank = Address(machine, Make(machine, 0xC000, Owner, Fixed | NoCross));
        oneBank.Should().Be((first & 0xFF_0000) + 0x1_0000);
    }

    /// <summary>
    ///  A block keeps its bytes when its size changes, also when it moves, but one that is locked cannot move.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void SizeChanges(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);
        uint handle = Make(machine, 0x20, Owner, attributes: 0);
        Make(machine, 0x20, Owner, Fixed);
        byte[] bytes = [.. Enumerable.Range(1, 0x20).Select(i => (byte)i)];
        Poke(machine, Buffer, bytes);
        Call(machine, PtrToHand, [.. Long(Buffer), .. Long(handle), .. Long(0x20)]).Should().Be(0);

        uint before = Address(machine, handle);
        Call(machine, SetHandleSize, [.. Long(0x1_2000), .. Long(handle)]).Should().Be(0);
        Address(machine, handle).Should().NotBe(before);
        Get(machine, GetHandleSize, Long(handle)).Should().Be(0x1_2000);
        Bytes(machine, Address(machine, handle), 0x20).Should().Equal(bytes);

        uint address = Address(machine, handle);
        Call(machine, SetHandleSize, [.. Long(0x10), .. Long(handle)]).Should().Be(0);
        Address(machine, handle).Should().Be(address);

        // A block right after a locked one keeps it from growing.
        uint locked = Make(machine, 0x100, Owner, FixedAddress | Locked, address: 0xE1_4000);
        Make(machine, 0x100, Owner, FixedAddress, address: 0xE1_4100);
        Call(machine, SetHandleSize, [.. Long(0x101), .. Long(locked)]).Should().Be(LockError);
        Get(machine, GetHandleSize, Long(locked)).Should().Be(0x100);
    }

    /// <summary>
    ///  A block that is purged leaves an empty handle, which can get memory again.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void PurgedBlockComesBack(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);
        uint handle = Make(machine, 0x100, Owner, attributes: 0);
        Call(machine, PurgeHandle, Long(handle)).Should().Be(PurgeError);
        Call(machine, SetPurge, [1, .. Long(handle)]).Should().Be(0);
        Call(machine, HLock, Long(handle)).Should().Be(0);
        Call(machine, PurgeHandle, Long(handle)).Should().Be(LockError);
        Call(machine, HUnlock, Long(handle)).Should().Be(0);
        Call(machine, RestoreHandle, Long(handle)).Should().Be(NotEmpty);
        Call(machine, PurgeHandle, Long(handle)).Should().Be(0);

        Address(machine, handle).Should().Be(0);
        Call(machine, CheckHandle, Long(handle)).Should().Be(0);
        Call(machine, SetHandleSize, [.. Long(0x200), .. Long(handle)]).Should().Be(Empty);
        Call(machine, HandToPtr, [.. Long(handle), .. Long(Buffer), .. Long(1)]).Should().Be(Empty);
        Call(machine, RestoreHandle, Long(handle)).Should().Be(0);
        Address(machine, handle).Should().NotBe(0);
        Get(machine, GetHandleSize, Long(handle)).Should().Be(0x100);

        Call(machine, PurgeHandle, Long(handle)).Should().Be(0);
        Call(machine, ReAllocHandle, [.. Long(0x300), Owner, FixedAddress, .. Long(0xE1_4000), .. Long(handle)]).Should().Be(0);
        Address(machine, handle).Should().Be(0xE1_4000);

        // A block with a fixed address does not come back by itself.
        Call(machine, SetPurge, [1, .. Long(handle)]).Should().Be(0);
        Call(machine, PurgeHandle, Long(handle)).Should().Be(0);
        Call(machine, RestoreHandle, Long(handle)).Should().Be(BadAttributes);
    }

    /// <summary>
    ///  The calls for an owner take all its blocks, and with a 0 for the auxiliary number those of every one.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void OwnerHasItsBlocks(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);
        uint first = Make(machine, 0x10, Owner, attributes: 0);
        uint second = Make(machine, 0x10, OwnerPart, attributes: 0);
        uint other = Make(machine, 0x10, owner: 0x1078, attributes: 0);

        Call(machine, HLockAll, Owner).Should().Be(0);
        (Attributes(first), Attributes(second), Attributes(other)).Should().Be((Locked, Locked, (ushort)0));
        Call(machine, HUnlockAll, OwnerPart).Should().Be(0);
        (Attributes(first), Attributes(second)).Should().Be((Locked, (ushort)0));
        Call(machine, SetPurgeAll, 3, Owner).Should().Be(0);
        (Attributes(first), Attributes(second), Attributes(other)).Should().Be(((ushort)(Locked | Purge3), Purge3, (ushort)0));

        // The locked one gives an error, and the others are purged.
        Call(machine, PurgeAll, Owner).Should().Be(LockError);
        (Address(machine, first) == 0, Address(machine, second) == 0).Should().Be((false, true));
        Call(machine, DisposeAll, Owner).Should().Be(0);
        (Address(machine, first) == 0, Address(machine, other) == 0).Should().Be((true, false));
        Call(machine, HLockAll, 0x0077).Should().Be(BadOwner);

        ushort Attributes(uint handle) => BinaryPrimitives.ReadUInt16LittleEndian(Bytes(machine, handle + 4, 2));
    }

    /// <summary>
    ///  The copies work up and down, over the end of a bank and onto themselves.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void CopiesCrossBanks(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);
        uint handle = Make(machine, 0x1_8000, Owner, Fixed);
        uint start = (Address(machine, handle) & 0xFF_0000) + 0x1_0000;
        byte[] bytes = [.. Enumerable.Range(1, 0x40).Select(i => (byte)i)];
        Poke(machine, Buffer, bytes);

        uint low = start - 0x18, high = start - 0x08;
        Move(Buffer, low);
        Bytes(machine, low, 0x40).Should().Equal(bytes);
        Move(low, high);
        Bytes(machine, high, 0x40).Should().Equal(bytes);
        Move(high, low);
        Bytes(machine, low, 0x40).Should().Equal(bytes);

        uint copy = Make(machine, 0x40, Owner, attributes: 0);
        uint source = Make(machine, 0x40, Owner, attributes: 0);
        Call(machine, PtrToHand, [.. Long(Buffer), .. Long(source), .. Long(0x40)]).Should().Be(0);
        Call(machine, HandToHand, [.. Long(source), .. Long(copy), .. Long(0x40)]).Should().Be(0);
        Call(machine, HandToPtr, [.. Long(copy), .. Long(Buffer + 0x40), .. Long(0x40)]).Should().Be(0);
        Bytes(machine, Buffer + 0x40, 0x40).Should().Equal(bytes);

        void Move(uint from, uint to) =>
            Call(machine, BlockMove, [.. Long(from), .. Long(to), .. Long(0x40)]).Should().Be(0);
    }

    /// <summary>
    ///  Without room for a new block, the blocks that can be purged go, those of the highest level first. That
    ///  writes over four bytes of page zero when the purge list was empty before. ROM 00 does not purge.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void PurgingMakesRoom(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);
        uint large = Get(machine, MaxBlock) & 0xFF_FF00;
        uint handle = Make(machine, large / 2, Owner, Purge3);
        uint keeps = Make(machine, large / 4, Owner, Purge1);
        Poke(machine, 0x000C, [0x11, 0x22, 0x33, 0x44]);

        (ushort error, uint made) = TryMake(machine, large / 2 - 0x2000, Owner, attributes: 0, address: 0);
        if (version == Apple2gsRomVersion.Rom00)
        {
            error.Should().Be(NoRoom);
            Address(machine, handle).Should().NotBe(0);
            return;
        }

        error.Should().Be(0);
        Address(machine, made).Should().NotBe(0);
        Address(machine, handle).Should().Be(0);
        Address(machine, keeps).Should().NotBe(0);
        Bytes(machine, 0x000C, 4).Should().Equal(BitConverter.GetBytes(handle));
    }

    /// <summary>
    ///  Compaction moves the blocks that can move up, with their bytes, and leaves the others.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void CompactionMovesBlocks(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = MachineWithMemory(version);
        uint upper = Make(machine, 0x1000, Owner, attributes: 0);
        uint lower = Make(machine, 0x20, Owner, attributes: 0);
        uint locked = Make(machine, 0x20, Owner, Locked);
        byte[] bytes = [.. Enumerable.Range(1, 0x20).Select(i => (byte)i)];
        Poke(machine, Buffer, bytes);
        Call(machine, PtrToHand, [.. Long(Buffer), .. Long(lower), .. Long(0x20)]).Should().Be(0);
        uint address = Address(machine, lower), stays = Address(machine, locked);
        Address(machine, upper).Should().Be(address + 0x20);

        Call(machine, DisposeHandle, Long(upper)).Should().Be(0);
        Call(machine, CompactMem).Should().Be(0);
        uint moved = Address(machine, lower);
        moved.Should().BeGreaterThanOrEqualTo(address + 0x1000);
        Bytes(machine, moved, 0x20).Should().Equal(bytes);
        Address(machine, locked).Should().Be(stays);
    }

    /// <summary>
    ///  ROM 03 counts the blocks that can be purged as free memory too, but not one that is locked, and purges the blocks
    ///  of all owners for owner 0.
    /// </summary>
    [TestMethod]
    public void PurgeableBlocksCountAsFree()
    {
        Apple2gsMachine machine = MachineWithMemory(Apple2gsRomVersion.Rom03);
        uint free = Get(machine, RealFreeMem);
        free.Should().Be(Get(machine, FreeMem));

        uint handle = Make(machine, 0x3000, Owner, Purge1);
        uint keeps = Make(machine, 0x0500, Owner, attributes: 0);
        Get(machine, FreeMem).Should().Be(free - 0x3500);
        Get(machine, RealFreeMem).Should().Be(free - 0x0500);

        Call(machine, HLock, Long(handle)).Should().Be(0);
        Get(machine, RealFreeMem).Should().Be(free - 0x3500);
        Call(machine, HUnlock, Long(handle)).Should().Be(0);

        // The error is about the firmware's own blocks, which are locked.
        Call(machine, PurgeAll, 0).Should().Be(LockError);
        Address(machine, handle).Should().Be(0);
        Address(machine, keeps).Should().NotBe(0);
        Get(machine, FreeMem).Should().Be(free - 0x0500);
    }

    /// <summary>
    ///  ROM 03 asks the routines of the out-of-memory queue before it purges anything and again after it, when there is no
    ///  room for a block. When a routine says the second time that it freed enough, and there is still no room, the call
    ///  does not return.
    /// </summary>
    [TestMethod]
    public void RoutinesAreAskedForMemory()
    {
        const ushort Header = 0x2200, Code = Header + 8, Freed = Code + 0x14, Stages = 0x2400, Count = 0x2410;

        Apple2gsMachine machine = MachineWithMemory(Apple2gsRomVersion.Rom03);
        Poke(machine, Header, [0, 0, 0, 0, 0, 0, 0x5A, 0xA5]);
        Poke(machine, Code,
        [
            0xAF, Count & 0xFF, Count >> 8, 0x00,       // lda l:Count
            0x0A, 0xAA,                                 // asl a, tax
            0xA3, 0x04,                                 // lda 4,s: the stage
            0x9F, Stages & 0xFF, Stages >> 8, 0x00,     // sta l:Stages,x
            0x8A, 0x4A, 0x1A,                           // txa, lsr a, inc a
            0x8F, Count & 0xFF, Count >> 8, 0x00,       // sta l:Count
            0xA9, 0x00, 0x00,                           // lda #0: the high word of the bytes that are free now
            0x83, 0x0C,                                 // sta 12,s
            0xA9, 0x00, 0x00, 0x83, 0x0A,               // lda #0, sta 10,s
            0xA3, 0x02, 0x83, 0x08,                     // the return address goes over the arguments
            0xA3, 0x01, 0x83, 0x07,
            0x68, 0x68, 0x68, 0x6B                      // pla, pla, pla, rtl
        ]);

        Call(machine, AddToOutOfMemoryQueue, Long(Buffer)).Should().Be(BadHeader);
        Call(machine, RemoveFromOutOfMemoryQueue, Long(Header)).Should().Be(NotInQueue);
        Call(machine, AddToOutOfMemoryQueue, Long(Header)).Should().Be(0);
        uint handle = Make(machine, 0x1000, Owner, Purge1);

        uint size = Get(machine, TotalMem);
        TryMake(machine, size, Owner, attributes: 0, address: 0).Error.Should().Be(NoRoom);
        Bytes(machine, Count, 1).Should().Equal(2);
        Bytes(machine, Stages, 4).Should().Equal(0, 0, 1, 0);
        Address(machine, handle).Should().Be(0);

        // Now the routine says that it freed $FF0000 bytes.
        Poke(machine, Freed, [0xFF]);
        ReadOnlySpan<ushort> arguments = [.. Long(size), Owner, 0, .. Long(0)];
        TryRun(machine, Program(NewHandle, hasResult: true, arguments), instructions: 2_000_000).Should().BeFalse();

        // Without it the call ends.
        machine = MachineWithMemory(Apple2gsRomVersion.Rom03);
        TryRun(machine, Program(NewHandle, hasResult: true, arguments), instructions: 2_000_000).Should().BeTrue();
    }

    // A machine at the prompt with 1 MB on its memory card.
    private static Apple2gsMachine MachineWithMemory(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version, expansion: 0x10_0000);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    // A long argument, its high word first as a program pushes it.
    private static ushort[] Long(uint value) => [(ushort)(value >> 16), (ushort)value];

    private static uint Address(Apple2gsMachine machine, uint handle) =>
        BinaryPrimitives.ReadUInt32LittleEndian(Bytes(machine, handle, 4)) & 0xFF_FFFF;

    private static uint Make(Apple2gsMachine machine, uint size, ushort owner, ushort attributes, uint address = 0)
    {
        (ushort error, uint handle) = TryMake(machine, size, owner, attributes, address);
        error.Should().Be(0);
        return handle;
    }

    private static (ushort Error, uint Handle) TryMake(Apple2gsMachine machine, uint size, ushort owner, ushort attributes, uint address) =>
        Call(machine, NewHandle, hasResult: true, [.. Long(size), owner, attributes, .. Long(address)]);

    private static uint Get(Apple2gsMachine machine, byte function, params ReadOnlySpan<ushort> arguments)
    {
        (ushort error, uint result) = Call(machine, function, hasResult: true, arguments);
        error.Should().Be(0);
        return result;
    }

    private static ushort Call(Apple2gsMachine machine, byte function, params ReadOnlySpan<ushort> arguments) =>
        Call(machine, function, hasResult: false, arguments).Error;

    // Calls a function. A result has 4 bytes.
    private static (ushort Error, uint Result) Call(
        Apple2gsMachine machine,
        byte function,
        bool hasResult,
        ReadOnlySpan<ushort> arguments)
    {
        Run(machine, Program(function, hasResult, arguments));
        byte[] results = Bytes(machine, Error, 6);
        return (BinaryPrimitives.ReadUInt16LittleEndian(results), BinaryPrimitives.ReadUInt32LittleEndian(results.AsSpan(2)));
    }

    // The code that calls a function through the Toolbox's dispatcher, in native mode with 16-bit registers.
    private static byte[] Program(byte function, bool hasResult, ReadOnlySpan<ushort> arguments)
    {
        List<byte> program = [0x18, 0xFB, 0xC2, 0x30];
        if (hasResult) { program.AddRange([0xF4, 0x00, 0x00, 0xF4, 0x00, 0x00]); }
        foreach (ushort argument in arguments) { program.AddRange([0xF4, (byte)argument, (byte)(argument >> 8)]); }
        program.AddRange([0xA2, 0x02, function, 0x22, 0x00, 0x00, 0xE1, 0x8D, Error & 0xFF, Error >> 8]);
        if (hasResult)
        {
            program.AddRange([0x68, 0x8D, Result & 0xFF, Result >> 8, 0x68, 0x8D, (Result + 2) & 0xFF, Result >> 8]);
        }

        program.AddRange([0x38, 0xFB]);
        return [.. program];
    }

    private static byte[] Bytes(Apple2gsMachine machine, uint address, int count)
    {
        byte[] bytes = new byte[count];
        for (int i = 0; i < count; i++) { bytes[i] = machine.Bus.Peek(address + (uint)i); }
        return bytes;
    }
}
