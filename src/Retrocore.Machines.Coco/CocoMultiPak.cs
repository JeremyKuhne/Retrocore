// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  Radio Shack's Multi-Pak Interface (26-3024): four slots for paks in the cartridge port, with a front-panel switch
///  and a slot-select register at <c>$FF7F</c> that choose which slot gets SCS, which gets CTS, and which drives CART.
/// </summary>
/// <remarks>
///  <para>
///   As its service manual has it, every line of the port is wired to all four slots but SCS, CTS and CART. A 74LS139
///   routes SCS (<c>$FF40-$FF5F</c>) to the slot that bits 0-1 of the select register name, and CTS (the ROM at
///   <c>$C000-$FEFF</c>) to the slot bits 4-5 name; a 74LS153 passes CART from that CTS slot alone. NMI and HALT reach
///   the computer from every slot, and so does a pak that decodes its own addresses, such as the RS-232 Pak at
///   <c>$FF68</c>: the data buffer passes <c>$FF40-$FF9F</c> from all of them.
///  </para>
///  <para>
///   At power-on and RESET the switch (S2) selects: one slot for both, so <c>$FF7F</c> reads <c>$CC</c>, <c>$DD</c>,
///   <c>$EE</c> or <c>$FF</c> for slots 1 to 4. The first write to the register latches all eight bits, and from then
///   until RESET the register selects and the switch does nothing; bits 2, 3, 6 and 7 only read back. The service manual
///   (its preliminary checks) pokes the slots with <c>POKE 65407</c> 0, 17, 34 and 51, and reads the latch back at
///   <c>$FF9F</c> too, which the original PAL decodes beside <c>$FF7F</c>. The CoCo 3 has the GIME at <c>$FF9F</c>, and
///   Tandy fitted Multi-Paks for it with a PAL that decodes <c>$FF7F</c> alone; a CoCo 3's bus passes the port
///   <c>$FF40-$FF8F</c> only, below the GIME, as with that PAL.
///  </para>
///  <para>
///   MAME's <c>coco_multi.cpp</c> has the same routing and switch, decodes <c>$FF7F</c> alone, and reads back the
///   register with bits 2, 3, 6 and 7 set. The owner's manual numbers the slots 1 to 4, slot 1 at the front, and
///   suggests the disk controller in slot 4. Its slots hold at most one disk controller and one RS-232 Pak: two paks
///   would both answer <c>$FF68</c>, and the machine's drives are one controller's.
///  </para>
/// </remarks>
public sealed class CocoMultiPak : CocoPak
{
    /// <summary>
    ///  The number of slots.
    /// </summary>
    public const int SlotCount = 4;

    /// <summary>
    ///  The slot-select register's address.
    /// </summary>
    public const ushort SelectAddress = 0xFF7F;

    /// <summary>
    ///  The original PAL's second address for the slot-select register.
    /// </summary>
    public const ushort SelectAlias = 0xFF9F;

    private const byte ScsMask = 0x03;
    private const byte CtsMask = 0x30;

    private readonly CocoPak?[] _slots = new CocoPak?[SlotCount];

    // The disk controller in a slot, which alone of the paks drives NMI and HALT, so that the processor's lines, looked
    // at twice a cycle, reach it directly.
    private CocoDiskController? _diskController;
    private int _switch;
    private byte _latch;
    private bool _latched;

    /// <summary>
    ///  Creates the Multi-Pak with its switch on a slot.
    /// </summary>
    /// <param name="switchSlot">The switch's slot, 1 to 4; the default is slot 4.</param>
    /// <exception cref="ArgumentOutOfRangeException">The slot is not 1 to 4.</exception>
    public CocoMultiPak(int switchSlot = SlotCount) => Switch = switchSlot;

    /// <summary>
    ///  Gets the slots' paks, slot 1 first; an empty slot is null.
    /// </summary>
    public IReadOnlyList<CocoPak?> Slots => _slots;

    /// <summary>
    ///  Gets or sets the front-panel switch's slot, 1 to 4. It selects at once until software writes the register.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The slot is not 1 to 4.</exception>
    public int Switch
    {
        get => _switch;
        set
        {
            ArgumentOutOfRangeException.ThrowIfLessThan(value, 1);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, SlotCount);
            _switch = value;
        }
    }

    /// <summary>
    ///  Gets whether software has written the slot-select register since RESET, so that the switch does nothing.
    /// </summary>
    public bool Latched => _latched;

    /// <summary>
    ///  Gets the slot-select register as <c>$FF7F</c> reads: what was written, or before that the switch's slot in
    ///  both fields with bits 2, 3, 6 and 7 set.
    /// </summary>
    public byte Select => _latched ? _latch : (byte)(0xCC | ((_switch - 1) * 0x11));

    /// <summary>
    ///  Gets the slot SCS goes to, 1 to 4.
    /// </summary>
    public int ScsSlot => (Select & ScsMask) + 1;

    /// <summary>
    ///  Gets the slot CTS goes to and CART comes from, 1 to 4.
    /// </summary>
    public int CtsSlot => ((Select & CtsMask) >> 4) + 1;

    /// <summary>
    ///  Puts a pak in a slot, or takes one out with null.
    /// </summary>
    /// <param name="slot">The slot, 1 to 4.</param>
    /// <param name="pak">The pak, or null.</param>
    /// <exception cref="ArgumentOutOfRangeException">The slot is not 1 to 4.</exception>
    /// <exception cref="ArgumentException">
    ///  The pak is a Multi-Pak or the Dragon's disk controller, is in another slot already, or is a second disk controller
    ///  or RS-232 Pak.
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   Taking a disk controller out does not eject or save its media; the caller keeps that responsibility.
    ///  </para>
    /// </remarks>
    public void Fit(int slot, CocoPak? pak)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(slot, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, SlotCount);
        if (pak is not null)
        {
            if (pak is CocoMultiPak)
            {
                throw new ArgumentException("A Multi-Pak does not fit a Multi-Pak's slot.", nameof(pak));
            }

            if (pak is DragonDiskController)
            {
                throw new ArgumentException("The Dragon's disk controller goes in a Dragon.", nameof(pak));
            }

            for (int other = 0; other < SlotCount; other++)
            {
                CocoPak? there = _slots[other];
                if (other == slot - 1 || there is null) { continue; }
                if (ReferenceEquals(there, pak))
                {
                    throw new ArgumentException($"The pak is in slot {other + 1} already.", nameof(pak));
                }

                if ((there, pak) is (CocoDiskController, CocoDiskController) or (CocoRs232Pak, CocoRs232Pak))
                {
                    string kind = pak is CocoDiskController ? "disk controller" : "RS-232 Pak";
                    throw new ArgumentException($"Slot {other + 1} has the {kind}; the Multi-Pak takes one.", nameof(pak));
                }
            }
        }

        _slots[slot - 1] = pak;
        _diskController = null;
        foreach (CocoPak? fitted in _slots)
        {
            if (fitted is CocoDiskController disk) { _diskController = disk; }
        }
    }

    /// <summary>
    ///  Gets the slot a pak is in.
    /// </summary>
    /// <param name="pak">The pak.</param>
    /// <returns>The slot, 1 to 4, or 0 when it is in none.</returns>
    public int SlotOf(CocoPak pak) => Array.IndexOf(_slots, pak) + 1;

    /// <inheritdoc/>
    internal override CocoCartridge? CtsRom => _slots[CtsSlot - 1]?.CtsRom;

    /// <summary>
    ///  Gets the disk controller in a slot, or null.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   NMI and HALT reach the computer from every slot; of the paks only the disk controller drives them.
    ///  </para>
    /// </remarks>
    internal CocoDiskController? DiskController => _diskController;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 74LS153 passes the CTS slot's CART alone.
    ///  </para>
    /// </remarks>
    internal override bool? Cart(bool q) => _slots[CtsSlot - 1]?.Cart(q);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every slot sees the access, as the bus is wired to all of them; SCS goes to the SCS slot alone. The register,
    ///   when addressed, drives the bus.
    ///  </para>
    /// </remarks>
    internal override byte? Read(ushort address, bool scs, byte floating)
    {
        int scsSlot = ScsSlot - 1;
        byte? value = null;
        for (int slot = 0; slot < SlotCount; slot++)
        {
            byte? driven = _slots[slot]?.Read(address, scs && slot == scsSlot, floating);
            value ??= driven;
        }

        return IsSelect(address) ? Select : value;
    }

    /// <inheritdoc/>
    internal override byte? Peek(ushort address, bool scs, byte floating)
    {
        if (IsSelect(address)) { return Select; }
        int scsSlot = ScsSlot - 1;
        for (int slot = 0; slot < SlotCount; slot++)
        {
            if (_slots[slot]?.Peek(address, scs && slot == scsSlot, floating) is { } value) { return value; }
        }

        return null;
    }

    /// <inheritdoc/>
    internal override void Write(ushort address, byte value, bool scs)
    {
        int scsSlot = ScsSlot - 1;
        for (int slot = 0; slot < SlotCount; slot++)
        {
            _slots[slot]?.Write(address, value, scs && slot == scsSlot);
        }

        if (IsSelect(address))
        {
            _latch = value;
            _latched = true;
        }
    }

    /// <inheritdoc/>
    internal override void Tick(int units)
    {
        foreach (CocoPak? pak in _slots) { pak?.Tick(units); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   RESET hands the selection back to the switch, and reaches every slot.
    ///  </para>
    /// </remarks>
    internal override void Reset()
    {
        _latched = false;
        foreach (CocoPak? pak in _slots) { pak?.Reset(); }
    }

    private static bool IsSelect(ushort address) => address is SelectAddress or SelectAlias;
}
