// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using Retrocore.Media.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  CoCo and Coleco cartridges through the shared device model, host actions and saved machine state.
/// </summary>
[TestClass]
public sealed class CartridgeHostTests
{
    /// <summary>
    ///  A direct CoCo slot reports its mount and reset state, and a reset clears a completed change.
    /// </summary>
    [TestMethod]
    public void CocoDirectCartridgeReportsAndResets()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coco-cartridge-").FullName;
        try
        {
            string first = Image(folder, "first.ccc", [0x12, 0x34]);
            string second = Image(folder, "second.rom", [0x56, 0x78]);
            using CocoDebugTarget target = Coco(new() { ["cartridge"] = first, ["autostart"] = false });
            ICartridgeSlot<CocoCartridge> slot = Slot<CocoCartridge>(target, CartridgeSlotIds.Cartridge);
            int generation = slot.MountGeneration;
            JsonObject json = Device(target, slot.Id);
            json.String("kind").Should().Be("cartridge");
            json.Int("mountGeneration").Should().Be(generation);
            json.Bool("launchOnly").Should().BeFalse();
            json.Bool("resetOnChange").Should().BeTrue();
            json.Bool("resetRequired").Should().BeFalse();
            json.String("board").Should().Be("ROM pack");
            json.String("source").Should().Be(first);
            json.String("sourceHash").Should().NotBeNull();
            json.Object("media")?.Int("generation").Should().Be(generation);
            json.Object("media")?.Object("source")?.Bool("saves").Should().BeFalse();
            slot.Info.SaveFormats.Should().BeEmpty();

            JsonObject answer = Act(target, slot.Id, "insert", new()
            {
                ["path"] = second,
                ["generation"] = generation
            }) ?? throw new AssertFailedException("The cartridge action did not answer.");

            answer.String("outcome").Should().Be("inserted");
            answer.Bool("resetRequired").Should().BeTrue();
            slot.MountGeneration.Should().NotBe(generation);
            slot.Cartridge?.Autostart.Should().BeFalse("the outgoing pack's choice is kept");
            target.Machine.Bus.Peek(0xC000).Should().Be(0x56);
            Device(target, slot.Id).Bool("resetRequired").Should().BeTrue();

            target.Reset();
            slot.ResetRequired.Should().BeFalse();
            Device(target, slot.Id).Bool("resetRequired").Should().BeFalse();
            Act(target, slot.Id, "eject", new() { ["mountGeneration"] = slot.MountGeneration })
                ?.String("outcome").Should().Be("ejected");

            slot.Media.Should().BeNull();
            slot.ResetRequired.Should().BeTrue();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Multi-Pak ROM slots are exact targets; only CTS needs reset, and hardware paks are launch-only.
    /// </summary>
    [TestMethod]
    public void CocoMultiPakTargetsExactSlotsAndReportsHardwareAsLaunchOnly()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coco-slots-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x11]);
            string second = Image(folder, "second.rom", [0x22]);
            string third = Image(folder, "third.rom", [0x33]);
            using CocoDebugTarget target = Coco(new()
            {
                ["multiPak"] = new JsonObject
                {
                    ["slots"] = new JsonArray("rs232Pak", first, null, null),
                    ["switch"] = 2
                }
            });

            target.Devices.Installed.Where(device => device.Kind == DeviceKind.Cartridge).Select(device => device.Id)
                .Should().Equal(CartridgeSlotIds.MultiPakSlot1, CartridgeSlotIds.MultiPakSlot2,
                    CartridgeSlotIds.MultiPakSlot3, CartridgeSlotIds.MultiPakSlot4);

            ICartridgeSlot<CocoCartridge> hardware = Slot<CocoCartridge>(target, CartridgeSlotIds.MultiPakSlot1);
            hardware.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.LaunchOnly);
            hardware.Info.Operations.Should().Be(MediaOperations.None);
            Device(target, hardware.Id).Bool("launchOnly").Should().BeTrue();

            ICartridgeSlot<CocoCartridge> selected = Slot<CocoCartridge>(target, CartridgeSlotIds.MultiPakSlot2);
            ICartridgeSlot<CocoCartridge> unselected = Slot<CocoCartridge>(target, CartridgeSlotIds.MultiPakSlot3);
            selected.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.ResetRequired);
            unselected.Capabilities.Should().NotHaveFlag(CartridgeSlotCapabilities.ResetRequired);
            Act(target, unselected.Id, "insert", new()
            {
                ["path"] = second, ["generation"] = unselected.MountGeneration
            })
                ?.Bool("resetRequired").Should().BeFalse();

            unselected.ResetRequired.Should().BeFalse();
            selected.Cartridge.Should().BeSameAs(target.Machine.Bus.CartridgeRom);

            target.Machine.Bus.Write(CocoMultiPak.SelectAddress, 0x20);
            unselected.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.ResetRequired);
            Act(target, unselected.Id, "insert", new()
            {
                ["path"] = third, ["generation"] = unselected.MountGeneration
            })
                ?.Bool("resetRequired").Should().BeTrue();

            target.Machine.Bus.MultiPak?.Slots[1].Should().BeSameAs(selected.Cartridge);
            target.Machine.Bus.MultiPak?.Slots[2].Should().BeSameAs(unselected.Cartridge);
            target.Machine.Bus.CartridgeRom.Should().BeSameAs(unselected.Cartridge);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A stale generation and an invalid candidate both leave the old CoCo cartridge and its generation untouched.
    /// </summary>
    [TestMethod]
    public void CocoFailedAndStaleInsertsKeepTheOldCartridge()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coco-failed-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            string bad = Image(folder, "bad.rom", []);
            using CocoDebugTarget target = Coco(new() { ["cartridge"] = first });
            ICartridgeSlot<CocoCartridge> slot = Slot<CocoCartridge>(target, CartridgeSlotIds.Cartridge);
            CocoCartridge? original = slot.Cartridge;
            int generation = slot.MountGeneration;

            Action stale = () => Act(target, slot.Id, "insert", new()
            {
                ["path"] = first, ["mountGeneration"] = generation - 1
            });

            stale.Should().Throw<InvalidOperationException>().WithMessage("*since you were asked*");
            Action failed = () => Act(target, slot.Id, "insert", new() { ["path"] = bad, ["generation"] = generation });
            failed.Should().Throw<ArgumentException>().WithMessage("*1 to 16 KB*");
            JsonObject candidate = new() { ["path"] = first, ["generation"] = generation, ["sha256"] = "wrong" };
            Action changed = () => Act(target, slot.Id, "insert", candidate);
            changed.Should().Throw<InvalidOperationException>().WithMessage("*changed since it was chosen*");
            slot.Cartridge.Should().BeSameAs(original);
            slot.MountGeneration.Should().Be(generation);
            slot.ResetRequired.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Coleco single-file cartridges hot-swap, reject stale generations and reset explicitly.
    /// </summary>
    [TestMethod]
    public void ColecoSingleFileCartridgeSwapsAndResets()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coleco-cartridge-").FullName;
        try
        {
            string first = Image(folder, "first.col", [0x55, 0xAA, 0x12]);
            string second = Image(folder, "second.rom", [0xAA, 0x55, 0x34]);
            using ColecoDebugTarget target = Coleco(new() { ["cartridge"] = first });
            ICartridgeSlot<ColecoCartridge> slot = Slot<ColecoCartridge>(target, CartridgeSlotIds.Cartridge);
            int generation = slot.MountGeneration;
            JsonObject json = Device(target, slot.Id);
            json.Bool("launchOnly").Should().BeFalse();
            json.Bool("resetOnChange").Should().BeTrue();
            json.Bool("resetRequired").Should().BeFalse();
            json.String("board").Should().Be("standard");
            json.String("source").Should().Be(first);
            slot.Info.SaveFormats.Should().BeEmpty();

            Action stale = () => Act(target, slot.Id, "insert", new()
            {
                ["path"] = second, ["generation"] = generation - 1
            });

            stale.Should().Throw<InvalidOperationException>().WithMessage("*since you were asked*");
            target.Machine.Bus.Peek(0x8002).Should().Be(0x12);
            Act(target, slot.Id, "insert", new() { ["path"] = second, ["generation"] = generation })
                ?.Bool("resetRequired").Should().BeTrue();

            target.Machine.Bus.Peek(0x8002).Should().Be(0x34);
            slot.MountGeneration.Should().NotBe(generation);
            Device(target, slot.Id).Bool("resetRequired").Should().BeTrue();

            target.Reset();
            slot.ResetRequired.Should().BeFalse();
            Act(target, slot.Id, "eject", new() { ["generation"] = slot.MountGeneration })
                ?.String("outcome").Should().Be("ejected");

            slot.Media.Should().BeNull();
            slot.ResetRequired.Should().BeTrue();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A Coleco split-file launch is explicit launch-only, and a failed live insert leaves a single-file mount alone.
    /// </summary>
    [TestMethod]
    public void ColecoSplitIsLaunchOnlyAndFailedInsertKeepsTheOldCartridge()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coleco-split-").FullName;
        try
        {
            string first = Image(folder, "first.col", [0x55, 0xAA]);
            string second = Image(folder, "second.col", [0x12, 0x34]);
            string bad = Image(folder, "bad.col", []);
            using ColecoDebugTarget split = Coleco(new() { ["cartridge"] = new JsonArray(first, second) });
            ICartridgeSlot<ColecoCartridge> fixedSlot = Slot<ColecoCartridge>(split, CartridgeSlotIds.Cartridge);
            fixedSlot.Capabilities.Should().HaveFlag(CartridgeSlotCapabilities.LaunchOnly);
            fixedSlot.Info.Operations.Should().Be(MediaOperations.None);
            Device(split, fixedSlot.Id).Bool("launchOnly").Should().BeTrue();
            Device(split, fixedSlot.Id).Object("media")?.Object("source")?.String("kind").Should().Be("split");
            Action launchOnly = () => Act(split, fixedSlot.Id, "insert", new() { ["path"] = first });
            launchOnly.Should().Throw<NotSupportedException>().WithMessage("*launch-only*");

            using ColecoDebugTarget target = Coleco(new() { ["cartridge"] = first });
            ICartridgeSlot<ColecoCartridge> slot = Slot<ColecoCartridge>(target, CartridgeSlotIds.Cartridge);
            ColecoCartridge? original = slot.Cartridge;
            int generation = slot.MountGeneration;
            Action failed = () => Act(target, slot.Id, "insert", new() { ["path"] = bad, ["generation"] = generation });
            failed.Should().Throw<ArgumentException>();
            slot.Cartridge.Should().BeSameAs(original);
            slot.MountGeneration.Should().Be(generation);
            slot.ResetRequired.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A Coleco debugger overlay is distinct and needs an explicit discard for that mount before replacement.
    /// </summary>
    [TestMethod]
    public void ColecoOverlayNeedsAnExplicitDiscard()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coleco-overlay-").FullName;
        try
        {
            string image = Image(folder, "game.col", [0x55, 0xAA, 0x12]);
            using ColecoDebugTarget target = Coleco();
            target.Load(0x8000, [0x3E, 0x05]);
            ICartridgeSlot<ColecoCartridge> slot = Slot<ColecoCartridge>(target, CartridgeSlotIds.Cartridge);
            int generation = slot.MountGeneration;
            slot.Source.Should().Be(MediaActions.CartridgeOverlay);
            Device(target, slot.Id).Object("media")?.Object("source")?.String("kind").Should().Be("overlay");

            JsonObject held = Act(target, slot.Id, "insert", new()
            {
                ["path"] = image, ["generation"] = generation
            }) ?? throw new AssertFailedException("The overlay was not asked about.");

            held.String("outcome").Should().Be("cartridgeOverlay");
            held.Int("generation").Should().Be(generation);
            slot.Source.Should().Be(MediaActions.CartridgeOverlay);
            Act(target, slot.Id, "insert", new()
            {
                ["path"] = image, ["generation"] = generation, ["discard"] = true
            })?.String("outcome").Should().Be("inserted");

            slot.Source.Should().Be(image);
            slot.ResetRequired.Should().BeTrue();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The Desktop's cartridge state exposes command availability and reset wording without save semantics.
    /// </summary>
    [TestMethod]
    public void DesktopCartridgeStateExposesCommandsAndReset()
    {
        using ColecoDebugTarget target = Coleco();
        ICartridgeSlot<ColecoCartridge> slot = Slot<ColecoCartridge>(target, CartridgeSlotIds.Cartridge);
        DeviceState empty = DeviceState.Of(slot);
        empty.Can(MediaOperations.Insert).Should().BeTrue();
        empty.Can(MediaOperations.Eject).Should().BeTrue();
        empty.Can(MediaOperations.Save).Should().BeFalse();

        slot.Insert(new([0x55, 0xAA]), "game.col", "COL");
        DeviceState mounted = DeviceState.Of(slot);
        mounted.Summary.Should().Contain("reset to start");
        mounted.Details.Should().Contain(row => row.Detail == "Save" && row.Value.Contains("not saved back"));
    }

    /// <summary>
    ///  The wire exposes the cartridge and rejects a stale action before the machine mutates it.
    /// </summary>
    [TestMethod]
    public void DapExposesCartridgeAndRejectsStaleGeneration()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-dap-").FullName;
        try
        {
            string image = Image(folder, "game.col", [0x55, 0xAA, 0x12]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "colecovision", ["roms"] = "sdk", ["controllers"] = false,
                ["stopOnEntry"] = true, ["sound"] = "off"
            });

            client.Request("configurationDone", []);
            client.Event("stopped");

            JsonObject listed = client.Request("retro/devices", []);
            JsonArray devices = listed.Array("devices") ?? throw new AssertFailedException("There are no devices.");
            JsonObject cartridge = devices.OfType<JsonObject>().Single(device => device.String("id") == CartridgeSlotIds.Cartridge);
            int generation = cartridge.Int("mountGeneration") ?? throw new AssertFailedException("There is no mount generation.");
            cartridge.String("kind").Should().Be("cartridge");
            cartridge.Bool("launchOnly").Should().BeFalse();

            client.Fails("retro/device", new()
            {
                ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "insert", ["path"] = image, ["generation"] = generation - 1
            }).Should().Contain("since you were asked");

            JsonObject inserted = client.Request("retro/device", new()
            {
                ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "insert", ["path"] = image, ["generation"] = generation
            });

            inserted.String("outcome").Should().Be("inserted");
            inserted.Bool("resetRequired").Should().BeTrue();
            client.Request("retro/reset", []);
            JsonObject reset = client.Request("retro/devices", []);
            reset.Array("devices")?.OfType<JsonObject>().Single(device => device.String("id") == CartridgeSlotIds.Cartridge)
                .Bool("resetRequired").Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The wire rejects a reset for an older cartridge mount without clearing the newer mount's reset.
    /// </summary>
    [TestMethod]
    public void DapCartridgeResetRejectsStaleGeneration()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-reset-dap-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            string second = Image(folder, "second.rom", [0x34]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["stopOnEntry"] = true, ["sound"] = "off"
            });

            client.Request("configurationDone", []);
            client.Event("stopped");
            JsonObject empty = CartridgeDevice(client.Request("retro/devices", []));
            int initial = empty.Int("mountGeneration") ?? throw new AssertFailedException("There is no mount generation.");
            JsonObject inserted = client.Request("retro/device", new()
            {
                ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "insert", ["path"] = first, ["generation"] = initial
            });

            int old = inserted.Int("generation") ?? throw new AssertFailedException("There is no inserted generation.");
            JsonObject replaced = client.Request("retro/device", new()
            {
                ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "insert", ["path"] = second, ["generation"] = old
            });

            int current = replaced.Int("generation") ?? throw new AssertFailedException("There is no replacement generation.");
            JsonObject stale = client.Request("retro/reset", new()
            {
                ["id"] = CartridgeSlotIds.Cartridge, ["generation"] = old
            });

            stale.String("outcome").Should().Be("stale");
            stale.Bool("stale").Should().BeTrue();
            stale.Int("generation").Should().Be(current);
            CartridgeDevice(client.Request("retro/devices", [])).Bool("resetRequired").Should().BeTrue();

            JsonObject reset = client.Request("retro/reset", new()
            {
                ["id"] = CartridgeSlotIds.Cartridge, ["mountGeneration"] = current
            });

            reset.String("outcome").Should().Be("reset");
            CartridgeDevice(client.Request("retro/devices", [])).Bool("resetRequired").Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Off-machine tokens survive a rebuild, and saved CoCo state keeps its path and autostart choice.
    /// </summary>
    [TestMethod]
    public void OffMachineCartridgeTokensAndSavedStateSurviveARebuild()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-off-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            string second = Image(folder, "second.rom", [0x34]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["cartridge"] = first, ["autostart"] = false
            };

            JsonObject described = OffMachine.Describe(new() { ["configuration"] = configuration });
            JsonObject device = CartridgeDevice(described);
            int token = device.Int("mountGeneration") ?? throw new AssertFailedException("There is no cartridge token.");
            JsonObject saved = described.Object("configuration") ?? throw new AssertFailedException("There is no saved state.");
            JsonObject? savedMedia = saved.Object("media")?.Object(CartridgeSlotIds.Cartridge);
            savedMedia?.Bool("autostart").Should().BeFalse();

            JsonObject changed = OffMachine.Change(new()
            {
                ["configuration"] = configuration.DeepClone(), ["machineState"] = saved.DeepClone(), ["request"] = "device",
                ["arguments"] = new JsonObject
                {
                    ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "insert", ["path"] = second,
                    ["generation"] = token, ["mountGeneration"] = token
                }
            });

            changed.String("outcome").Should().Be("inserted");
            JsonObject next = changed.Object("configuration") ?? throw new AssertFailedException("There is no changed state.");
            JsonObject? nextMedia = next.Object("media")?.Object(CartridgeSlotIds.Cartridge);
            nextMedia?.String("path").Should().Be(second);
            nextMedia?.Bool("autostart").Should().BeFalse();
            JsonObject staleArguments = new()
            {
                ["configuration"] = configuration.DeepClone(), ["machineState"] = next.DeepClone(), ["request"] = "device",
                ["arguments"] = new JsonObject
                {
                    ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "insert", ["path"] = second, ["generation"] = token
                }
            };

            Action stale = () => OffMachine.Change(staleArguments);
            stale.Should().Throw<InvalidOperationException>().WithMessage("*since you were asked*");
            JsonObject restore = new()
            {
                ["configuration"] = configuration.DeepClone(), ["machineState"] = next.DeepClone()
            };

            File.WriteAllBytes(second, [0x99]);
            JsonObject mismatch = OffMachine.Describe(restore);
            CartridgeDevice(mismatch).Object("media")?.String("label").Should().Be(first);
            string? problems = mismatch["problems"]?.ToJsonString();
            problems.Should().Contain("changed since it was chosen");
            File.WriteAllBytes(second, [0x34]);
            File.Delete(first);
            JsonObject rebuilt = OffMachine.Describe(restore);
            CartridgeDevice(rebuilt).Object("media")?.String("label").Should().Be(second);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Ejecting the ROM from an implicit CoCo Multi-Pak keeps that slot and its topology on a rebuild.
    /// </summary>
    [TestMethod]
    public void CocoImplicitMultiPakSavedEjectKeepsTheSlot()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-coco-implicit-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["cartridge"] = first, ["diskController"] = true
            };

            JsonObject described = OffMachine.Describe(new() { ["configuration"] = configuration });
            JsonObject device = CartridgeDevice(described, CartridgeSlotIds.MultiPakSlot3);
            int token = device.Int("mountGeneration") ?? throw new AssertFailedException("There is no cartridge token.");
            JsonObject saved = described.Object("configuration") ?? throw new AssertFailedException("There is no saved state.");
            JsonObject changed = OffMachine.Change(new()
            {
                ["configuration"] = configuration.DeepClone(), ["machineState"] = saved.DeepClone(), ["request"] = "device",
                ["arguments"] = new JsonObject
                {
                    ["id"] = CartridgeSlotIds.MultiPakSlot3, ["action"] = "eject", ["generation"] = token
                }
            });

            changed.String("outcome").Should().Be("ejected");
            JsonObject next = changed.Object("configuration") ?? throw new AssertFailedException("There is no changed state.");
            JsonObject? media = next.Object("media");
            media?.ContainsKey(CartridgeSlotIds.MultiPakSlot3).Should().BeTrue();
            File.Delete(first);
            JsonObject restore = new()
            {
                ["configuration"] = configuration.DeepClone(), ["machineState"] = next.DeepClone()
            };

            JsonObject rebuilt = OffMachine.Describe(restore);
            JsonObject slot = CartridgeDevice(rebuilt, CartridgeSlotIds.MultiPakSlot3);
            slot["media"].Should().BeNull();
            slot.Bool("launchOnly").Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The same ROM with a different CoCo autostart choice is a different off-machine mount.
    /// </summary>
    [TestMethod]
    public void OffMachineCartridgeTokenChangesWhenAutostartChanges()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-autostart-").FullName;
        try
        {
            string image = Image(folder, "game.rom", [0x12]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["cartridge"] = image, ["autostart"] = true
            };

            JsonObject described = OffMachine.Describe(new() { ["configuration"] = configuration });
            int old = CartridgeDevice(described).Int("mountGeneration") ?? throw new AssertFailedException("There is no cartridge token.");
            JsonObject saved = described.Object("configuration") ?? throw new AssertFailedException("There is no saved state.");
            JsonObject changed = OffMachine.Change(new()
            {
                ["configuration"] = configuration.DeepClone(), ["machineState"] = saved.DeepClone(), ["request"] = "device",
                ["arguments"] = new JsonObject
                {
                    ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "insert", ["path"] = image,
                    ["generation"] = old, ["autostart"] = false
                }
            });

            changed.String("outcome").Should().Be("inserted");
            JsonObject next = changed.Object("configuration") ?? throw new AssertFailedException("There is no changed state.");
            next.Object("media")?.Object(CartridgeSlotIds.Cartridge)?.Bool("autostart").Should().BeFalse();
            Action stale = () => OffMachine.Change(new()
            {
                ["configuration"] = configuration.DeepClone(), ["machineState"] = next.DeepClone(), ["request"] = "device",
                ["arguments"] = new JsonObject
                {
                    ["id"] = CartridgeSlotIds.Cartridge, ["action"] = "eject", ["generation"] = old
                }
            });

            stale.Should().Throw<InvalidOperationException>().WithMessage("*since you were asked*");
            int token = CartridgeDevice(changed).Int("mountGeneration") ?? throw new AssertFailedException("There is no changed token.");
            token.Should().NotBe(old);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A saved direct CoCo cartridge is in the launch even when the hardware options are explicitly false.
    /// </summary>
    [TestMethod]
    public void SavedCocoCartridgeWithDisabledHardwareIsInLaunch()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-disabled-").FullName;
        try
        {
            string image = Image(folder, "game.rom", [0x12]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["diskController"] = false, ["rs232Pak"] = false
            };

            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.Cartridge] = new JsonObject { ["path"] = image, ["autostart"] = false }
                }
            };

            JsonObject launch = LaunchMedia.WithSaved(configuration, saved);
            launch.String("cartridge").Should().Be(image);
            launch.Bool("autostart").Should().BeFalse();
            using CocoDebugTarget target = CocoDebugTarget.Launch(launch);
            ICartridgeSlot<CocoCartridge> slot = Slot<CocoCartridge>(target, CartridgeSlotIds.Cartridge);
            slot.Cartridge?.Autostart.Should().BeFalse();
            slot.ResetRequired.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A saved CoCo Multi-Pak slot omitted from the launch array is fitted before the machine is built.
    /// </summary>
    [TestMethod]
    public void SavedMultiPakCartridgeBeyondLaunchArrayIsInLaunch()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-omitted-").FullName;
        try
        {
            string image = Image(folder, "game.rom", [0x12]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["multiPak"] = new JsonObject { ["slots"] = new JsonArray((JsonNode?)null), ["switch"] = 4 }
            };

            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.MultiPakSlot4] = new JsonObject { ["path"] = image, ["autostart"] = false }
                }
            };

            JsonObject launch = LaunchMedia.WithSaved(configuration, saved);
            JsonArray? slots = launch.Object("multiPak")?.Array("slots");
            slots?.Count.Should().Be(4);
            JsonObject? pack = slots?[3] as JsonObject;
            pack?.String("path").Should().Be(image);
            using CocoDebugTarget target = CocoDebugTarget.Launch(launch);
            ICartridgeSlot<CocoCartridge> slot = Slot<CocoCartridge>(target, CartridgeSlotIds.MultiPakSlot4);
            slot.Cartridge?.Autostart.Should().BeFalse();
            slot.ResetRequired.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A cartridge restore that could not be applied at launch still needs a real reset.
    /// </summary>
    [TestMethod]
    public void CartridgeRestoreAfterLaunchKeepsResetRequired()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-restore-").FullName;
        try
        {
            string image = Image(folder, "game.rom", [0x12]);
            using CocoDebugTarget target = Coco();
            ICartridgeSlot<CocoCartridge> slot = Slot<CocoCartridge>(target, CartridgeSlotIds.Cartridge);
            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.Cartridge] = new JsonObject { ["path"] = image }
                }
            };

            MachineConfiguration.Restore(target, saved).Should().BeEmpty();
            slot.Cartridge.Should().NotBeNull();
            slot.ResetRequired.Should().BeTrue();
            target.Reset();
            JsonObject empty = new()
            {
                ["media"] = new JsonObject { [CartridgeSlotIds.Cartridge] = null }
            };

            MachineConfiguration.Restore(target, empty).Should().BeEmpty();
            slot.Cartridge.Should().BeNull();
            slot.ResetRequired.Should().BeTrue();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A direct bus change before the first device read is runtime state, not a host launch mount.
    /// </summary>
    [TestMethod]
    public void CocoBusCartridgeBeforeFirstDeviceReadRequiresReset()
    {
        using CocoDebugTarget target = Coco();
        CocoCartridge cartridge = new([0x12]);
        target.Machine.Bus.CartridgePort = cartridge;
        ICartridgeSlot<CocoCartridge> slot = Slot<CocoCartridge>(target, CartridgeSlotIds.Cartridge);
        slot.Cartridge.Should().BeSameAs(cartridge);
        slot.ResetRequired.Should().BeTrue();
    }

    /// <summary>
    ///  Desktop reset actions reject another host and a newer slot generation without clearing either pending reset.
    /// </summary>
    [TestMethod]
    public void DesktopCartridgeResetRejectsAnotherHostAndGeneration()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-desktop-reset-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            string second = Image(folder, "second.rom", [0x34]);
            using MachineHost origin = new(new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false
            });

            using MachineHost current = new(new()
            {
                ["machine"] = "colecovision", ["roms"] = "sdk", ["controllers"] = false
            });

            origin.DeviceAction(CartridgeSlotIds.Cartridge, "insert", new() { ["path"] = first });
            DeviceState old = origin.DeviceStates().Single(device => device.Id == CartridgeSlotIds.Cartridge);
            current.DeviceAction(CartridgeSlotIds.Cartridge, "insert", new() { ["path"] = first });
            bool another = MachinePane.ResetCartridge(origin, current, old);
            current.DeviceStates().Single(device => device.Id == CartridgeSlotIds.Cartridge).ResetRequired.Should().BeTrue();

            origin.DeviceAction(CartridgeSlotIds.Cartridge, "insert", new() { ["path"] = second });
            bool newer = MachinePane.ResetCartridge(origin, origin, old);
            origin.DeviceStates().Single(device => device.Id == CartridgeSlotIds.Cartridge).ResetRequired.Should().BeTrue();
            another.Should().BeFalse();
            newer.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The Desktop host validates a cartridge reset itself, not through a separate device read.
    /// </summary>
    [TestMethod]
    public void DesktopCartridgeHostResetRejectsStaleGeneration()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-host-reset-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            string second = Image(folder, "second.rom", [0x34]);
            using MachineHost host = new(new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false
            });

            host.DeviceAction(CartridgeSlotIds.Cartridge, "insert", new() { ["path"] = first });
            int old = host.DeviceStates().Single(device => device.Id == CartridgeSlotIds.Cartridge).Generation
                ?? throw new AssertFailedException("There is no cartridge generation.");

            host.DeviceAction(CartridgeSlotIds.Cartridge, "insert", new() { ["path"] = second });
            int current = host.DeviceStates().Single(device => device.Id == CartridgeSlotIds.Cartridge).Generation
                ?? throw new AssertFailedException("There is no replacement generation.");

            host.ResetCartridge(CartridgeSlotIds.Cartridge, old).Should().BeFalse();
            host.DeviceStates().Single(device => device.Id == CartridgeSlotIds.Cartridge).ResetRequired.Should().BeTrue();
            host.ResetCartridge(CartridgeSlotIds.Cartridge, current).Should().BeTrue();
            host.DeviceStates().Single(device => device.Id == CartridgeSlotIds.Cartridge).ResetRequired.Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Every saved ROM in an implicit CoCo Multi-Pak is in the launch layout, beside its launch cartridge and hardware.
    /// </summary>
    [TestMethod]
    public void SavedImplicitMultiPakSlotsAreInLaunch()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-implicit-slots-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            string second = Image(folder, "second.rom", [0x34]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["diskController"] = true, ["rs232Pak"] = true
            };

            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.MultiPakSlot2] = new JsonObject { ["path"] = second, ["autostart"] = false },
                    [CartridgeSlotIds.MultiPakSlot3] = new JsonObject { ["path"] = first, ["autostart"] = true }
                }
            };

            JsonObject launch = LaunchMedia.WithSaved(configuration, saved);
            JsonArray? slots = launch.Object("multiPak")?.Array("slots");
            slots?.Count.Should().Be(4);
            (slots?[0] as JsonValue)?.GetValue<string>().Should().Be("rs232Pak");
            JsonObject? slot2Saved = slots?[1] as JsonObject;
            slot2Saved.Should().NotBeNull();
            slot2Saved?.String("path").Should().Be(second);
            (slots?[2] as JsonObject)?.String("path").Should().Be(first);
            (slots?[3] as JsonValue)?.GetValue<string>().Should().Be("diskController");
            using CocoDebugTarget target = CocoDebugTarget.Launch(launch);
            ICartridgeSlot<CocoCartridge> slot2 = Slot<CocoCartridge>(target, CartridgeSlotIds.MultiPakSlot2);
            slot2.Cartridge.Should().NotBeNull();
            slot2.Cartridge?.Autostart.Should().BeFalse();
            slot2.ResetRequired.Should().BeFalse();
            Slot<CocoCartridge>(target, CartridgeSlotIds.MultiPakSlot3).Cartridge.Should().NotBeNull();

            JsonObject onlySlot2 = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.MultiPakSlot2] = new JsonObject { ["path"] = second }
                }
            };

            JsonObject sparse = LaunchMedia.WithSaved(configuration, onlySlot2);
            JsonArray? sparseSlots = sparse.Object("multiPak")?.Array("slots");
            JsonObject? sparseSlot2 = sparseSlots?[1] as JsonObject;
            sparseSlot2.Should().NotBeNull();
            sparseSlot2?.String("path").Should().Be(second);

            JsonObject withPack = (JsonObject)configuration.DeepClone();
            withPack["cartridge"] = first;
            JsonObject packLaunch = LaunchMedia.WithSaved(withPack, onlySlot2);
            JsonArray? packSlots = packLaunch.Object("multiPak")?.Array("slots");
            JsonValue? launchPack = packSlots?[2] as JsonValue;
            launchPack.Should().NotBeNull();
            launchPack?.GetValue<string>().Should().Be(first);

            JsonObject withRs232 = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["cartridge"] = first, ["rs232Pak"] = true
            };

            JsonObject slot4Saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.MultiPakSlot4] = new JsonObject { ["path"] = second }
                }
            };

            JsonArray? rs232Slots = LaunchMedia.WithSaved(withRs232, slot4Saved).Object("multiPak")?.Array("slots");
            JsonObject? slot4 = rs232Slots?[3] as JsonObject;
            slot4.Should().NotBeNull();
            slot4?.String("path").Should().Be(second);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Empty disk entries do not request a controller when an implicit CoCo layout gains an explicit slot.
    /// </summary>
    [TestMethod]
    public void ImplicitMultiPakConversionAllowsEmptyDisksWhenControllerIsDisabled()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-empty-disks-").FullName;
        try
        {
            string first = Image(folder, "first.rom", [0x12]);
            string savedRom = Image(folder, "slot4.rom", [0x34]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["cartridge"] = first, ["rs232Pak"] = true, ["diskController"] = false,
                ["disks"] = new JsonArray((JsonNode?)null)
            };

            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.MultiPakSlot4] = new JsonObject { ["path"] = savedRom }
                }
            };

            using CocoDebugTarget original = CocoDebugTarget.Launch(configuration);
            original.Machine.Bus.DiskController.Should().BeNull();
            JsonObject launch = LaunchMedia.WithSaved(configuration, saved);
            JsonArray? slots = launch.Object("multiPak")?.Array("slots");
            slots.Should().NotBeNull();
            (slots?[0] as JsonValue)?.GetValue<string>().Should().Be("rs232Pak");
            (slots?[3] as JsonObject)?.String("path").Should().Be(savedRom);
            launch["diskController"].Should().BeNull();
            launch["rs232Pak"].Should().BeNull();
            using CocoDebugTarget converted = CocoDebugTarget.Launch(launch);
            converted.Machine.Bus.DiskController.Should().BeNull();
            converted.Machine.Bus.Rs232Pak.Should().NotBeNull();
            Slot<CocoCartridge>(converted, CartridgeSlotIds.MultiPakSlot3).Cartridge.Should().NotBeNull();
            Slot<CocoCartridge>(converted, CartridgeSlotIds.MultiPakSlot4).Source.Should().Be(savedRom);

            JsonObject requested = (JsonObject)configuration.DeepClone();
            requested["disks"] = new JsonArray(Path.Join(folder, "real.dsk"));
            JsonObject invalid = LaunchMedia.WithSaved(requested, saved);
            Action withDisk = () => CocoDebugTarget.Launch(invalid);
            withDisk.Should().Throw<ArgumentException>().WithMessage("*disks need a disk controller*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A null disk entry does not request the implicit controller, so a saved ROM keeps slot 4.
    /// </summary>
    [TestMethod]
    public void ImplicitMultiPakConversionDoesNotRequestControllerForNullDisks()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-null-disks-").FullName;
        try
        {
            string cartridge = Image(folder, "first.rom", [0x12]);
            string savedRom = Image(folder, "slot4.rom", [0x34]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["cartridge"] = cartridge, ["rs232Pak"] = true,
                ["disks"] = new JsonArray((JsonNode?)null)
            };

            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.MultiPakSlot4] = new JsonObject { ["path"] = savedRom }
                }
            };

            JsonObject launch = LaunchMedia.WithSaved(configuration, saved);
            JsonArray? slots = launch.Object("multiPak")?.Array("slots");
            JsonObject? slot4 = slots?[3] as JsonObject;
            slot4.Should().NotBeNull();
            slot4?.String("path").Should().Be(savedRom);
            (slots?[0] as JsonValue)?.GetValue<string>().Should().Be("rs232Pak");
            (slots?[2] as JsonValue)?.GetValue<string>().Should().Be(cartridge);
            launch.Object("multiPak")?.Int("switch").Should().Be(3);

            using CocoDebugTarget original = CocoDebugTarget.Launch(configuration);
            original.Machine.Bus.DiskController.Should().BeNull();
            original.Machine.Bus.Rs232Pak.Should().NotBeNull();
            original.Machine.Bus.CartridgeRom.Should().NotBeNull();
            using CocoDebugTarget converted = CocoDebugTarget.Launch(launch);
            converted.Machine.Bus.DiskController.Should().BeNull();
            converted.Machine.Bus.Rs232Pak.Should().NotBeNull();
            Slot<CocoCartridge>(converted, CartridgeSlotIds.MultiPakSlot3).Source.Should().Be(cartridge);
            Slot<CocoCartridge>(converted, CartridgeSlotIds.MultiPakSlot4).Source.Should().Be(savedRom);

            JsonObject forced = (JsonObject)configuration.DeepClone();
            forced["diskController"] = true;
            using CocoDebugTarget withController = CocoDebugTarget.Launch(forced);
            withController.Machine.Bus.DiskController.Should().NotBeNull();

            string disk = Image(folder, "real.dsk", JvcFormat.Write(JvcFormat.Formatted()));
            JsonObject requested = (JsonObject)configuration.DeepClone();
            requested["disks"] = new JsonArray(null, disk);
            JsonArray? requestedSlots = LaunchMedia.WithSaved(requested, saved).Object("multiPak")?.Array("slots");
            (requestedSlots?[3] as JsonValue)?.GetValue<string>().Should().Be("diskController");
            using CocoDebugTarget withDisk = CocoDebugTarget.Launch(requested);
            withDisk.Machine.Bus.DiskController.Should().NotBeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Literal hardware names in the launch cartridge path stay ROM paths when copied into an implicit Multi-Pak.
    /// </summary>
    /// <param name="name">The relative ROM filename, also a hardware slot keyword.</param>
    [TestMethod]
    [DataRow("diskController")]
    [DataRow("rs232Pak")]
    public void ImplicitMultiPakConversionKeepsHardwareNamedCartridgeAsRom(string name)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-cartridge-literal-").FullName;
        string literal = Path.GetFullPath(name);
        bool created = false;
        try
        {
            using (FileStream file = new(literal, FileMode.CreateNew, FileAccess.Write))
            {
                created = true;
                file.WriteByte(0x12);
            }

            string savedRom = Image(folder, "slot4.rom", [0x34]);
            JsonObject configuration = new()
            {
                ["machine"] = "coco", ["roms"] = "sdk", ["controllers"] = false,
                ["cartridge"] = name, ["rs232Pak"] = true, ["diskController"] = false, ["autostart"] = false
            };

            JsonObject saved = new()
            {
                ["media"] = new JsonObject
                {
                    [CartridgeSlotIds.MultiPakSlot4] = new JsonObject { ["path"] = savedRom }
                }
            };

            using CocoDebugTarget original = CocoDebugTarget.Launch(configuration);
            original.Machine.Bus.CartridgeRom.Should().NotBeNull();
            JsonObject launch = LaunchMedia.WithSaved(configuration, saved);
            JsonArray? slots = launch.Object("multiPak")?.Array("slots");
            slots.Should().NotBeNull();
            JsonObject? pack = slots?[2] as JsonObject;
            pack.Should().NotBeNull();
            pack?.String("path").Should().Be(name);
            (slots?[3] as JsonObject)?.String("path").Should().Be(savedRom);
            using CocoDebugTarget converted = CocoDebugTarget.Launch(launch);
            converted.Machine.Bus.MultiPak?.Slots[2].Should().BeOfType<CocoCartridge>();
            converted.Machine.Bus.Peek(0xC000).Should().Be(0x12);
            ICartridgeSlot<CocoCartridge> slot3 = Slot<CocoCartridge>(converted, CartridgeSlotIds.MultiPakSlot3);
            slot3.Source.Should().Be(literal);
            slot3.Cartridge?.Autostart.Should().BeFalse();
            Slot<CocoCartridge>(converted, CartridgeSlotIds.MultiPakSlot4).Source.Should().Be(savedRom);
        }
        finally
        {
            if (created) { File.Delete(literal); }
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A cartridge row with unchanged text still replaces its actions when its host or mount changes.
    /// </summary>
    [TestMethod]
    public void DesktopCartridgeRowRevisionRefreshesUnchangedActions()
    {
        ViewTree tree = new();
        List<string> calls = [];
        tree.Show([new TreeNode
        {
            Id = "cartridge", Label = "Cartridge", Revision = "first:1", Command = () => calls.Add("first")
        }]);

        tree.Click("cartridge").Should().BeTrue();
        tree.Show([new TreeNode
        {
            Id = "cartridge", Label = "Cartridge", Revision = "second:1", Command = () => calls.Add("second")
        }]);

        tree.Click("cartridge").Should().BeTrue();
        calls.Should().Equal("first", "second");
    }

    /// <summary>
    ///  A row that asks to be revealed, as a disk the machine ejected, opens the closed rows above it as it appears;
    ///  one closed since stays closed until another appears, also when the row goes and comes back.
    /// </summary>
    [TestMethod]
    public void DesktopTreeOpensForARowThatAppears()
    {
        ViewTree tree = new();
        void Show(params string[] ejected) => tree.Show([new TreeNode
        {
            Id = "controller", Label = "Controller", State = TreeState.Expanded, Children = [new TreeNode
            {
                Id = "drive", Label = "Drive", Description = $"{ejected.Length}", State = TreeState.Collapsed,
                Children = [.. ejected.Select(id => new TreeNode { Id = id, Label = id, Reveal = true })],
            }],
        }]);

        string[] Rows() => [.. tree.Shown.Select(row => row.Label)];

        Show();
        tree.Click("controller").Should().BeTrue();
        Rows().Should().Equal("Controller");
        Show("k-1");
        Rows().Should().Equal("Controller", "Drive", "k-1");
        tree.Click("drive").Should().BeTrue();
        Show("k-1", "k-2");
        Rows().Should().Equal("Controller", "Drive", "k-1", "k-2");
        tree.Click("drive").Should().BeTrue();
        Show("k-2");
        Rows().Should().Equal("Controller", "Drive");
        Show();
        Show("k-2");
        Rows().Should().Equal("Controller", "Drive");
    }

    private static CocoDebugTarget Coco(JsonObject? extra = null)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["controllers"] = false };
        if (extra is not null)
        {
            foreach ((string key, JsonNode? value) in extra) { args[key] = value?.DeepClone(); }
        }

        return CocoDebugTarget.Launch(args);
    }

    private static ColecoDebugTarget Coleco(JsonObject? extra = null)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["controllers"] = false };
        if (extra is not null)
        {
            foreach ((string key, JsonNode? value) in extra) { args[key] = value?.DeepClone(); }
        }

        return ColecoDebugTarget.Launch(args);
    }

    private static ICartridgeSlot<T> Slot<T>(IDebugTarget target, string id) where T : class =>
        target.Devices.Installed.OfType<ICartridgeSlot<T>>().Single(slot => slot.Id == id);

    private static JsonObject Device(IDebugTarget target, string id) =>
        DeviceJson.Write(target.Devices.Installed).Array("devices")?.OfType<JsonObject>().Single(device => device.String("id") == id)
            ?? throw new AssertFailedException($"There is no {id} device.");

    private static JsonObject CartridgeDevice(JsonObject response, string id = CartridgeSlotIds.Cartridge)
    {
        JsonArray devices = response.Array("devices") ?? throw new AssertFailedException("There are no devices.");
        return devices.OfType<JsonObject>().Single(device => device.String("id") == id);
    }

    private static JsonObject? Act(IDebugTarget target, string id, string action, JsonObject args)
    {
        IDevice device = target.Devices.Installed.Single(candidate => candidate.Id == id);
        return MediaActions.Device(device, action, args, (what, with) => target.Devices.DeviceAction(device, what, with));
    }

    private static string Image(string folder, string name, byte[] bytes)
    {
        string path = Path.Join(folder, name);
        File.WriteAllBytes(path, bytes);
        return path;
    }
}
