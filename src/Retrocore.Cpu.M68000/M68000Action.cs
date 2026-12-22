// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  The register and latch transfers a 68000 micro-program makes between its bus cycles.
/// </summary>
internal enum M68000Action : byte
{
    /// <summary>
    ///  Takes the prefetched extension word into the extension latch.
    /// </summary>
    TakeExtension,

    /// <summary>
    ///  Takes the prefetched word as the extension latch's high word.
    /// </summary>
    TakeExtensionHigh,

    /// <summary>
    ///  Takes the prefetched word as the extension latch's low word.
    /// </summary>
    TakeExtensionLow,

    /// <summary>
    ///  Loads a whole register into the data latch.
    /// </summary>
    LoadRegister,

    /// <summary>
    ///  Copies the data latch into the source latch, for an operation that takes two operands.
    /// </summary>
    LatchSource,

    /// <summary>
    ///  Applies an <see cref="M68000Operation"/> at a size to the data latch, with the source latch.
    /// </summary>
    Operate,

    /// <summary>
    ///  Loads all ones or zeros at byte size into the data latch from a condition, as Scc does.
    /// </summary>
    SetCondition,

    /// <summary>
    ///  Exchanges two whole registers.
    /// </summary>
    Exchange,

    /// <summary>
    ///  Loads the opcode's quick count (1 to 8, from bits 11 to 9) into the data latch, as ADDQ and SUBQ do.
    /// </summary>
    LoadQuick,

    /// <summary>
    ///  Loads the address latch into the data latch, as PEA does.
    /// </summary>
    AddressToData,

    /// <summary>
    ///  Shifts or rotates the data latch at a size by the source latch's count (modulo 64), or by one for a memory
    ///  shift, setting the flags; the first value holds the kind (bits 1 and 2: arithmetic, logical, rotate with X,
    ///  rotate), the direction (bit 0, set for left) and bit 3 for a count of one.
    /// </summary>
    Shift,

    /// <summary>
    ///  Tests a bit of the data latch, numbered by the source latch modulo the size's bits, into Z, then leaves it,
    ///  changes, clears or sets it as the first value (0 to 3) says.
    /// </summary>
    BitOperation,

    /// <summary>
    ///  Moves the address latch on by a signed byte, as MOVEM does between registers.
    /// </summary>
    StepAddress,

    /// <summary>
    ///  Loads the extension latch, at a size, into the data latch.
    /// </summary>
    LoadImmediate,

    /// <summary>
    ///  Addresses an address register's value: (An).
    /// </summary>
    AddressRegister,

    /// <summary>
    ///  Addresses an address register's value for a source (An)+, stepping it past a byte or word at once; a long
    ///  one's <see cref="Increment"/> steps it once both words' cycles are done.
    /// </summary>
    PostIncrement,

    /// <summary>
    ///  Steps an address register back by the operand's size and addresses it: -(An).
    /// </summary>
    PreDecrement,

    /// <summary>
    ///  Addresses an address register's value less an operand's size, leaving the register for a
    ///  <see cref="LoadEffectiveAddress"/> after the first word's cycle, as a long MOVE to -(An) does after its first
    ///  write and a long ADDX or SUBX after each operand's first read.
    /// </summary>
    PreDecrementLater,

    /// <summary>
    ///  Addresses an address register plus the extension's displacement: (d16,An).
    /// </summary>
    DisplacedRegister,

    /// <summary>
    ///  Addresses an address register plus an index and the extension's displacement: (d8,An,Xn).
    /// </summary>
    IndexedRegister,

    /// <summary>
    ///  Addresses the extension's sign-extended word: (xxx).W.
    /// </summary>
    AbsoluteShort,

    /// <summary>
    ///  Addresses the extension's long word: (xxx).L.
    /// </summary>
    AbsoluteLong,

    /// <summary>
    ///  Addresses the extension word's own address plus its displacement: (d16,PC).
    /// </summary>
    DisplacedProgram,

    /// <summary>
    ///  Addresses the extension word's own address plus an index and a displacement: (d8,PC,Xn).
    /// </summary>
    IndexedProgram,

    /// <summary>
    ///  Sets N and Z from the data latch at a size and clears V and C, as MOVE does.
    /// </summary>
    MoveFlags,

    /// <summary>
    ///  Stores the data latch, at a size, into a data register.
    /// </summary>
    StoreData,

    /// <summary>
    ///  Stores the data latch into an address register, sign-extending a word.
    /// </summary>
    StoreAddress,

    /// <summary>
    ///  Stores the address latch into an address register, as LEA does.
    /// </summary>
    LoadEffectiveAddress,

    /// <summary>
    ///  Continues at the address latch.
    /// </summary>
    Jump,

    /// <summary>
    ///  Addresses a branch's target from the opcode's displacement byte.
    /// </summary>
    BranchShort,

    /// <summary>
    ///  Addresses a branch's target from the extension's displacement word.
    /// </summary>
    BranchWord,

    /// <summary>
    ///  Loads the address after the instruction into the data latch.
    /// </summary>
    ReturnAddress,

    /// <summary>
    ///  Steps the stack pointer back by four and addresses it.
    /// </summary>
    Push,

    /// <summary>
    ///  Addresses the stack pointer and steps it on by four.
    /// </summary>
    Pop,

    /// <summary>
    ///  Loads the data latch into the address latch.
    /// </summary>
    DataToAddress,

    /// <summary>
    ///  Starts an address or bus error's frame: supervisor mode, no trace, the stack pointer seven words lower.
    /// </summary>
    BeginGroupZero,

    /// <summary>
    ///  Addresses the frame on the supervisor stack, the data latch holding the word to write next.
    /// </summary>
    FrameWord,

    /// <summary>
    ///  Loads the opcode's low byte, sign-extended, into the data latch, as MOVEQ does.
    /// </summary>
    SignedOpcodeByte,

    /// <summary>
    ///  Decrements a data register's low word, as DBcc does.
    /// </summary>
    DecrementCounter,

    /// <summary>
    ///  Addresses the word at the program counter, which an expired DBcc reads and discards.
    /// </summary>
    CounterExpired,

    /// <summary>
    ///  Sets the program counter an address error stacks from here on, as a signed offset from the prefetch's
    ///  address when the instruction started.
    /// </summary>
    FaultProgramCounter,

    /// <summary>
    ///  Sets the program counter an address error stacks to the address latch, as BSR's to an odd target.
    /// </summary>
    FaultAtAddress,

    /// <summary>
    ///  Steps an address register past an operand of the given size, after (An)+'s cycles: a long source's, or
    ///  any destination's, which a faulting write leaves unstepped.
    /// </summary>
    Increment,

    /// <summary>
    ///  Sets N and Z from the data latch's low word and clears V and C, as a long MOVE from memory to (An), (An)+ or
    ///  (xxx).L does before its first write.
    /// </summary>
    LowWordFlags,

    /// <summary>
    ///  Sets N and Z from the long data latch, keeping V and C, as a long MOVE from a register or an immediate to
    ///  (d16,An) or (d8,An,Xn) does before its first write.
    /// </summary>
    NegativeZero,

    /// <summary>
    ///  Addresses an exception vector.
    /// </summary>
    Vector,

    /// <summary>
    ///  Multiplies a data register's low word by the data latch's, unsigned or signed (first 0 or 1), into the whole
    ///  register (second), then ends the instruction: the last prefetch and an idle that grows with the source's bits.
    /// </summary>
    Multiply,

    /// <summary>
    ///  Divides a data register (second) by the data latch's low word, unsigned or signed (first 0 or 1), then ends
    ///  the instruction: an idle that depends on the operands and the last prefetch, or the divide-by-zero trap.
    /// </summary>
    Divide,

    /// <summary>
    ///  Checks a data register's low word (first) against zero and the data latch's bound, as CHK does, then ends the
    ///  instruction: an idle and the last prefetch, or an idle and the CHK trap.
    /// </summary>
    CheckBounds,

    /// <summary>
    ///  Starts a group 1 or 2 exception's frame: the program counter to stack (after the instruction, or the opcode's
    ///  own address if first is 1, or the next instruction's if first is 2, as a trace stacks it), supervisor mode, no
    ///  trace, and the stack pointer three words lower.
    /// </summary>
    BeginTrap,

    /// <summary>
    ///  Starts an interrupt's frame: the next instruction's address to stack, supervisor mode, no trace, the mask
    ///  raised to the level (first), and the stack pointer three words lower.
    /// </summary>
    BeginInterrupt,

    /// <summary>
    ///  Addresses the vector the interrupt acknowledge returned.
    /// </summary>
    AcknowledgedVector,

    /// <summary>
    ///  ANDs, ORs, EORs or moves (first 0 to 3) the source latch into the condition codes, or into the whole status
    ///  register if second is 1, swapping the stack pointers if S changes.
    /// </summary>
    ApplyToStatus,

    /// <summary>
    ///  Loads the status register into the data latch's low word, as MOVE from SR does.
    /// </summary>
    LoadStatus,

    /// <summary>
    ///  Points the program counter back at the end of the instruction, so the prefetch fetches again from there.
    /// </summary>
    Refetch,

    /// <summary>
    ///  Lets go of the RESET line, which RESET holds low.
    /// </summary>
    ResetDevices,

    /// <summary>
    ///  Stops fetching until an interrupt, as STOP does.
    /// </summary>
    Stop,

    /// <summary>
    ///  Copies an address register (first) into the user stack pointer, from supervisor mode.
    /// </summary>
    ToUserStack,

    /// <summary>
    ///  Copies the user stack pointer into an address register (first), from supervisor mode.
    /// </summary>
    FromUserStack,

    /// <summary>
    ///  Sets N and Z from the data latch's byte and clears V and C, then sets the byte's bit 7, as TAS does.
    /// </summary>
    TestAndSet,

    /// <summary>
    ///  Loads a byte of a data register (first), shifted down by the second, into the data latch, as MOVEP writes it.
    /// </summary>
    RegisterByte,

    /// <summary>
    ///  Stores the data latch's low byte into a data register (first) at the bit position the second gives, as MOVEP
    ///  reads it.
    /// </summary>
    StoreByte
}
