// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  ROM cartridge slots have stable identities and do not borrow writable-media semantics.
/// </summary>
[TestClass]
public sealed partial class CartridgeSlotTests
{
    private const CartridgeSlotCapabilities HotSwap = CartridgeSlotCapabilities.Insert | CartridgeSlotCapabilities.Eject;

    /// <summary>
    ///  Slot ids stay with the physical slot; generations identify each mount, including rebuilt slots and disks.
    /// </summary>
    [TestMethod]
    public void IdsAreStableAndGenerationsAreProcessWide()
    {
        int media = MountGenerations.Next();
        FakeSlot slot = new();
        FakeSlot rebuilt = new();
        FakeSlot right = new(CartridgeSlotIds.RightCartridge);
        slot.Id.Should().Be(CartridgeSlotIds.Cartridge);
        rebuilt.Id.Should().Be(slot.Id);
        right.Id.Should().Be(CartridgeSlotIds.RightCartridge);
        slot.MountGeneration.Should().BeGreaterThan(media);
        rebuilt.MountGeneration.Should().BeGreaterThan(slot.MountGeneration);
        right.MountGeneration.Should().BeGreaterThan(rebuilt.MountGeneration);
        MountGenerations.Next().Should().BeGreaterThan(right.MountGeneration);

        int empty = slot.MountGeneration;
        string rom = "game";
        slot.Insert(rom, "game.rom", "ROM");
        int first = slot.MountGeneration;
        CartridgeMount<string>? firstMount = slot.Mount;
        first.Should().BeGreaterThan(empty);
        slot.Insert(rom, "game.rom", "ROM");
        int second = slot.MountGeneration;
        second.Should().BeGreaterThan(first, "the same cartridge put in again is another mount");
        slot.Mount.Should().NotBeSameAs(firstMount);
        slot.Eject().Should().BeTrue();
        int ejected = slot.MountGeneration;
        ejected.Should().BeGreaterThan(second);
        slot.Eject().Should().BeFalse();
        slot.MountGeneration.Should().Be(ejected);
        slot.Id.Should().Be(CartridgeSlotIds.Cartridge);
    }

    /// <summary>
    ///  A failed replacement leaves the old cartridge, provenance, generation and pending reset in place.
    /// </summary>
    [TestMethod]
    public void FailedReplacementLeavesTheOldMountUntouched()
    {
        string original = "original";
        FakeSlot slot = new(capabilities: HotSwap | CartridgeSlotCapabilities.ResetRequired);
        slot.Insert(original, "original.rom", "ROM", "standard", "original-source", "original-hash");
        CartridgeMount<string>? mount = slot.Mount;
        int generation = slot.MountGeneration;
        slot.ResetRequired.Should().BeTrue();

        Action failed = () => slot.Insert("bad", "bad.rom", "ROM", "bad-board", "bad-source", "bad-hash");
        failed.Should().Throw<ArgumentException>().WithMessage("*bad cartridge*");
        slot.Cartridge.Should().BeSameAs(original);
        slot.Mount.Should().BeSameAs(mount);
        slot.Media.Should().Be(new MediaState("original.rom", "ROM", WriteProtected: true, Changed: false));
        slot.Board.Should().Be("standard");
        slot.Source.Should().Be("original-source");
        slot.SourceHash.Should().Be("original-hash");
        slot.MountGeneration.Should().Be(generation);
        slot.ResetRequired.Should().BeTrue();

        string replacement = "replacement";
        slot.Insert(replacement, "replacement.rom", "ROM");
        slot.Cartridge.Should().BeSameAs(replacement);
        slot.Mount.Should().NotBeSameAs(mount);
        slot.MountGeneration.Should().BeGreaterThan(generation);
        slot.Board.Should().BeNull();
        slot.Source.Should().BeNull();
        slot.SourceHash.Should().BeNull();
    }

    /// <summary>
    ///  A reset requirement is latched only after a successful mutation and is not cleared by an empty eject.
    /// </summary>
    [TestMethod]
    public void ResetIsReportedAndAcknowledgedWithoutChangingIdentity()
    {
        FakeSlot slot = new(capabilities: HotSwap | CartridgeSlotCapabilities.ResetRequired);
        slot.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.ResetRequired);
        slot.ResetRequired.Should().BeFalse();
        slot.Eject().Should().BeFalse();
        slot.ResetRequired.Should().BeFalse();

        slot.Insert("game", "game.rom", "ROM");
        int generation = slot.MountGeneration;
        slot.ResetRequired.Should().BeTrue();
        slot.AcknowledgeReset(generation);
        slot.ResetRequired.Should().BeFalse();
        slot.MountGeneration.Should().Be(generation);
        slot.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.ResetRequired);

        slot.Eject().Should().BeTrue();
        slot.ResetRequired.Should().BeTrue();
        int empty = slot.MountGeneration;
        slot.Eject().Should().BeFalse();
        slot.MountGeneration.Should().Be(empty);
        slot.ResetRequired.Should().BeTrue();
        slot.AcknowledgeReset();
        slot.ResetRequired.Should().BeFalse();
    }

    /// <summary>
    ///  A reset acknowledged for an older mount cannot clear the current mount's requirement.
    /// </summary>
    [TestMethod]
    public void StaleResetAcknowledgementDoesNotClearANewerMount()
    {
        FakeSlot slot = new(capabilities: HotSwap | CartridgeSlotCapabilities.ResetRequired);
        slot.Insert("first", "first.rom", "ROM");
        int old = slot.MountGeneration;
        slot.Insert("second", "second.rom", "ROM");
        int current = slot.MountGeneration;
        Action stale = () => slot.AcknowledgeReset(old);
        stale.Should().Throw<InvalidOperationException>().WithMessage("*since the reset was requested*");
        slot.ResetRequired.Should().BeTrue();
        slot.MountGeneration.Should().Be(current);
        slot.AcknowledgeReset(current);
        slot.ResetRequired.Should().BeFalse();
    }

    /// <summary>
    ///  An acknowledgement for A waits for an in-flight replacement and cannot clear B's reset.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task ResetAcknowledgementWaitsForAnInFlightReplacement()
    {
        TimeSpan timeout = TimeSpan.FromSeconds(10);
        using ManualResetEventSlim checking = new();
        using ManualResetEventSlim release = new();
        using ManualResetEventSlim started = new();
        bool pause = false;
        FakeSlot slot = new(capabilities: HotSwap | CartridgeSlotCapabilities.ResetRequired, resetRequired: () =>
        {
            if (Volatile.Read(ref pause))
            {
                checking.Set();
                release.Wait(timeout).Should().BeTrue("the test releases the replacement");
            }

            return true;
        });

        slot.Insert("A", "A.rom", "ROM");
        int old = slot.MountGeneration;
        Volatile.Write(ref pause, value: true);
        Task insertion = Task.Run(() => slot.Insert("B", "B.rom", "ROM"));
        Task acknowledgement = Task.CompletedTask;
        try
        {
            checking.Wait(timeout).Should().BeTrue("the replacement reached the reset policy");
            ICartridgeSlot contract = slot;
            acknowledgement = Task.Run(() =>
            {
                started.Set();
                contract.AcknowledgeReset(old);
            });

            started.Wait(timeout).Should().BeTrue("the acknowledgement started");
            acknowledgement.Wait(TimeSpan.FromSeconds(1)).Should().BeFalse("the replacement still owns the slot");
        }
        finally
        {
            release.Set();
            await insertion.WaitAsync(timeout).ConfigureAwait(continueOnCapturedContext: false);
        }

        InvalidOperationException failure = await Assert.ThrowsExactlyAsync<InvalidOperationException>(
            () => acknowledgement.WaitAsync(timeout));

        failure.Message.Should().Contain("since the reset was requested");
        slot.Cartridge.Should().Be("B");
        slot.ResetRequired.Should().BeTrue();
    }

    /// <summary>
    ///  An unselected slot can change without reset; a selected slot latches a reset even if selection later moves.
    /// </summary>
    [TestMethod]
    public void ConditionalResetFollowsTheCurrentSelection()
    {
        bool selected = false;
        FakeSlot slot = new(resetRequired: () => selected);
        slot.Insert("first", "first.rom", "ROM");
        slot.Capabilities.Should().NotHaveFlag(CartridgeSlotCapabilities.ResetRequired);
        slot.ResetRequired.Should().BeFalse();

        selected = true;
        slot.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.ResetRequired);
        slot.Insert("second", "second.rom", "ROM");
        slot.ResetRequired.Should().BeTrue();
        selected = false;
        slot.Capabilities.Should().NotHaveFlag(CartridgeSlotCapabilities.ResetRequired);
        slot.ResetRequired.Should().BeTrue("a completed selected-slot change still awaits reset");
        slot.Insert("third", "third.rom", "ROM");
        slot.ResetRequired.Should().BeTrue("a later unselected change cannot clear the pending reset");
        slot.AcknowledgeReset();
        slot.ResetRequired.Should().BeFalse();
        slot.Eject().Should().BeTrue();
        slot.ResetRequired.Should().BeFalse();
    }

    /// <summary>
    ///  A supplied reset predicate overrides the fixed capability for both advertisement and mutations.
    /// </summary>
    [TestMethod]
    public void ResetPredicateOverridesTheFixedCapability()
    {
        bool selected = false;
        FakeSlot slot = new(capabilities: HotSwap | CartridgeSlotCapabilities.ResetRequired, resetRequired: () => selected);
        slot.Capabilities.Should().Be(HotSwap);
        slot.Insert("first", "first.rom", "ROM");
        slot.ResetRequired.Should().BeFalse();

        selected = true;
        slot.Capabilities.Should().Be(HotSwap | CartridgeSlotCapabilities.ResetRequired);
        slot.Insert("second", "second.rom", "ROM");
        slot.ResetRequired.Should().BeTrue();

        selected = false;
        slot.Capabilities.Should().Be(HotSwap);
        slot.ResetRequired.Should().BeTrue("the earlier selected change still awaits reset");
        slot.AcknowledgeReset();
        slot.Eject().Should().BeTrue();
        slot.ResetRequired.Should().BeFalse();
    }

    /// <summary>
    ///  A launch-only slot accepts its initial cartridge but refuses runtime insert and eject without changing it.
    /// </summary>
    [TestMethod]
    public void LaunchOnlyAcceptsAnInitialCartridgeButNoRuntimeActions()
    {
        string rom = "launch";
        CartridgeMount<string> initial = new(rom, "launch.rom", "ROM", "launch-board");
        FakeSlot slot = new(capabilities: CartridgeSlotCapabilities.LaunchOnly, initial: initial);
        int generation = slot.MountGeneration;
        slot.Cartridge.Should().BeSameAs(rom);
        slot.Mount.Should().BeSameAs(initial);
        slot.Info.Operations.Should().Be(MediaOperations.None);
        slot.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.LaunchOnly);
        slot.ResetRequired.Should().BeFalse();

        Action insert = () => slot.Insert("runtime", "runtime.rom", "ROM");
        Action eject = () => slot.Eject();
        insert.Should().Throw<NotSupportedException>();
        eject.Should().Throw<NotSupportedException>();
        slot.Cartridge.Should().BeSameAs(rom);
        slot.MountGeneration.Should().Be(generation);
        slot.ResetRequired.Should().BeFalse();
    }

    /// <summary>
    ///  ROM slots expose input formats and insert/eject but no save, record or mutable-medium operations.
    /// </summary>
    [TestMethod]
    public void RomOnlyMetadataDoesNotAssumeAMutableMedium()
    {
        FakeSlot slot = new();
        slot.Kind.Should().Be(DeviceKind.Cartridge);
        slot.Activity.Should().Be(DeviceActivity.Idle);
        slot.Info.Formats.Should().Equal("rom");
        slot.Info.SaveFormats.Should().BeEmpty();
        slot.Info.RecordFormats.Should().BeEmpty();
        slot.Info.Operations.Should().Be(MediaOperations.Insert | MediaOperations.Eject);
        IDevice device = slot;
        (device is IMediumSlot).Should().BeFalse();
        slot.Media.Should().BeNull();

        slot.Insert("game", "game.rom", "ROM", "standard", "image", "hash");
        slot.Media.Should().Be(new MediaState("game.rom", "ROM", WriteProtected: true, Changed: false));
        slot.Board.Should().Be("standard");
        slot.Source.Should().Be("image");
        slot.SourceHash.Should().Be("hash");
        slot.Eject().Should().BeTrue();
        slot.Media.Should().BeNull();
        slot.Board.Should().BeNull();
        slot.Source.Should().BeNull();
        slot.SourceHash.Should().BeNull();
    }

    /// <summary>
    ///  Insert and eject are independent, and unsupported actions do not alter the mount.
    /// </summary>
    [TestMethod]
    public void InsertAndEjectCapabilitiesAreIndependent()
    {
        FakeSlot insertOnly = new(capabilities: CartridgeSlotCapabilities.Insert);
        insertOnly.Info.Operations.Should().Be(MediaOperations.Insert);
        insertOnly.Insert("game", "game.rom", "ROM");
        int generation = insertOnly.MountGeneration;
        Action eject = () => insertOnly.Eject();
        eject.Should().Throw<NotSupportedException>();
        insertOnly.MountGeneration.Should().Be(generation);

        CartridgeMount<string> initial = new("launch", "launch.rom", "ROM");
        FakeSlot ejectOnly = new(capabilities: CartridgeSlotCapabilities.Eject, initial: initial);
        ejectOnly.Info.Operations.Should().Be(MediaOperations.Eject);
        Action insert = () => ejectOnly.Insert("game", "game.rom", "ROM");
        insert.Should().Throw<NotSupportedException>();
        ejectOnly.Mount.Should().BeSameAs(initial);
        ejectOnly.Eject().Should().BeTrue();
        ejectOnly.Eject().Should().BeFalse();
    }

    /// <summary>
    ///  Invalid capabilities and writable-media metadata are rejected rather than silently advertised.
    /// </summary>
    [TestMethod]
    public void InvalidCapabilitiesAndWritableMetadataAreRejected()
    {
        CartridgeSlotCapabilities conflict = CartridgeSlotCapabilities.LaunchOnly | CartridgeSlotCapabilities.Insert;
        Action launchAndInsert = () => new FakeSlot(capabilities: conflict);
        launchAndInsert.Should().Throw<ArgumentException>().WithMessage("*launch-only*");
        Action unknown = () => new FakeSlot(capabilities: (CartridgeSlotCapabilities)16);
        unknown.Should().Throw<ArgumentOutOfRangeException>();

        DeviceInfo save = Info() with { SaveFormats = ["rom"] };
        Action saveFormats = () => new CartridgeSlot<string>("cartridge", save, HotSwap);
        saveFormats.Should().Throw<ArgumentException>().WithMessage("*no save*");
        DeviceInfo record = Info() with { RecordFormats = ["rom"] };
        Action recordFormats = () => new CartridgeSlot<string>("cartridge", record, HotSwap);
        recordFormats.Should().Throw<ArgumentException>().WithMessage("*no save*");
        DeviceInfo writable = Info() with { Operations = MediaOperations.Save };
        Action operations = () => new CartridgeSlot<string>("cartridge", writable, HotSwap);
        operations.Should().Throw<ArgumentException>().WithMessage("*no save*");
        DeviceInfo mismatch = Info() with { Operations = MediaOperations.Eject };
        Action mismatched = () => new CartridgeSlot<string>("cartridge", mismatch, HotSwap);
        mismatched.Should().Throw<ArgumentException>().WithMessage("*do not match*");
    }

    /// <summary>
    ///  Invalid mount metadata is rejected before replacing the old cartridge or changing its generation.
    /// </summary>
    [TestMethod]
    public void InvalidMountMetadataDoesNotReplaceTheOldCartridge()
    {
        string original = "original";
        FakeSlot slot = new(initial: new(original, "original.rom", "ROM"));
        int generation = slot.MountGeneration;
        Action emptyLabel = () => slot.Insert("new", "", "ROM");
        emptyLabel.Should().Throw<ArgumentException>();
        slot.Cartridge.Should().BeSameAs(original);
        slot.MountGeneration.Should().Be(generation);
        slot.ResetRequired.Should().BeFalse();
    }

    private static DeviceInfo Info() => new()
    {
        Name = "Cartridge",
        Description = "A fake ROM cartridge slot",
        Controller = "Fake bus",
        Formats = ["rom"]
    };
}
