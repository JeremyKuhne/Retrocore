// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Apple2;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A machine's services read what its target says: <see cref="IDebugTarget.Input"/> types through the target's
///  keyboard, <see cref="IDebugTarget.Devices"/> lists its devices and hardware, <see cref="IDebugTarget.Program"/> loads
///  into its memory, <see cref="IDebugTarget.Displays"/> shows its video, and the SoftCard's Z80 view shares its
///  machine's input, devices and displays but loads into its own memory.
/// </summary>
[TestClass]
public sealed class DebugTargetServicesTests
{
    /// <summary>
    ///  The Apple IIe's input service types into its keyboard and reports what the target reports.
    /// </summary>
    [TestMethod]
    public void InputTypesThroughTheTarget()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        IInputService input = ((IDebugTarget)target).Input;
        input.Should().BeSameAs(((IDebugTarget)target).Input, "the service is made once");
        input.MaximumKey.Should().Be(target.MaximumKey);
        input.TypingPace.Should().Be(target.TypingPace);
        input.SupportsGuestInput.Should().Be(target.SupportsGuestInput);

        input.Key('A').Should().BeTrue();
        machine.Bus.Peek(0xC000).Should().Be(0xC1, "the key is waiting, with its strobe set");
        input.PendingKeys.Should().Be(1, "the one key is waiting");
    }

    /// <summary>
    ///  The SoftCard's Z80 view types through its machine's keyboard.
    /// </summary>
    [TestMethod]
    public void SoftCardSharesTheMachinesInput()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).Input.Should().BeSameAs(((IDebugTarget)target).Input);
        ((IDebugTarget)softCard).Input.Key('Z').Should().BeTrue();
        machine.Bus.Peek(0xC000).Should().Be(0xDA, "the key reaches the Apple's keyboard");
    }

    /// <summary>
    ///  The Apple IIe's device service lists what the target lists and carries out its requests.
    /// </summary>
    [TestMethod]
    public void DevicesListWhatTheTargetLists()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        IDeviceService devices = ((IDebugTarget)target).Devices;
        devices.Should().BeSameAs(((IDebugTarget)target).Devices, "the service is made once");
        devices.Installed.Should().BeSameAs(target.InstalledDevices);
        devices.Hardware().Select(row => row.Id).Should().Equal(target.Hardware().Select(row => row.Id));
        devices.Cards().Should().NotBeNull("the IIe has slots");
        devices.Cards()?.ToJsonString().Should().Be(target.Cards()?.ToJsonString());
        devices.Requests.Should().BeSameAs(target.Requests);
        devices.Requests.Should().ContainKey("apple2/sound");
    }

    /// <summary>
    ///  The SoftCard's Z80 view lists its machine's devices and hardware.
    /// </summary>
    [TestMethod]
    public void SoftCardSharesTheMachinesDevices()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).Devices.Should().BeSameAs(((IDebugTarget)target).Devices);
        softCard.InstalledDevices.Should().BeSameAs(target.InstalledDevices);
        softCard.Hardware().Select(row => row.Id).Should().Equal(target.Hardware().Select(row => row.Id));
    }

    /// <summary>
    ///  The Apple IIe's program service loads into main RAM and reports what the target reports.
    /// </summary>
    [TestMethod]
    public void ProgramLoadsThroughTheTarget()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        IProgramService program = ((IDebugTarget)target).Program;
        program.Should().BeSameAs(((IDebugTarget)target).Program, "the service is made once");
        program.DefaultLoadAddress.Should().Be(0x6000);
        program.ProgramArea.Should().Be(Apple2MemoryArea.MainRam);
        program.ContractModel.Should().Be(target.ContractModel);
        program.CharacterSet.Should().BeSameAs(target.CharacterSet);

        program.Load(0x6000, [0xA9, 0x5A]);
        machine.Bus.Peek(0x6000).Should().Be(0xA9);
        machine.Bus.Peek(0x6001).Should().Be(0x5A);
    }

    /// <summary>
    ///  The SoftCard's Z80 view has its own program service: a program loads by default at the Z80's 0100h.
    /// </summary>
    [TestMethod]
    public void SoftCardHasItsOwnProgram()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        IProgramService program = ((IDebugTarget)softCard).Program;
        program.Should().NotBeSameAs(((IDebugTarget)target).Program);
        program.DefaultLoadAddress.Should().Be(0x0100);
        program.ContractModel.Should().Be("SoftCard");
        program.CharacterSet.Should().BeSameAs(target.CharacterSet, "the Z80 shows the Apple's characters");
    }

    /// <summary>
    ///  The Apple IIe has one display, which renders and picks monitors through the target.
    /// </summary>
    [TestMethod]
    public void DisplayShowsTheTargetsVideo()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        IReadOnlyList<IDisplay> displays = ((IDebugTarget)target).Displays;
        displays.Should().ContainSingle();
        displays.Should().BeSameAs(((IDebugTarget)target).Displays, "the list is made once");
        IDisplay display = displays[0];
        display.Id.Should().Be("main");
        display.Kind.Should().Be(DisplayKind.Raster);
        display.Size.Should().Be(target.VideoSize);
        display.Render().Length.Should().Be(display.Size.Width * display.Size.Height * 4);
        display.Monitors.Should().Equal(target.Screens);

        display.Monitor = DebugScreens.Green;
        target.Screen.Should().Be(DebugScreens.Green);
        JsonObject video = display.Video() ?? throw new AssertFailedException("No video state.");
        video.Int("width").Should().Be(display.Size.Width);
    }

    /// <summary>
    ///  The SoftCard's Z80 view shows its machine's displays.
    /// </summary>
    [TestMethod]
    public void SoftCardSharesTheMachinesDisplays()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).Displays.Should().BeSameAs(((IDebugTarget)target).Displays);
    }

    /// <summary>
    ///  The Apple IIe's display state is its machine, display, device and sound parts, then its displays and whether
    ///  it runs.
    /// </summary>
    [TestMethod]
    public void DisplayStateIsItsParts()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        JsonObject state = target.DisplayState(running: true);
        string[] machineKeys = ["machine", "model", "cycles"];
        string[] displayKeys = ["columns", "rows", "scanline", "columnClock", "video", "screen", "screens"];
        string[] deviceKeys = ["disk", "mockingboard", "mouse", "fastDisk"];
        string[] keys = [.. machineKeys, .. displayKeys, .. deviceKeys, "sound", "displays", "running"];
        state.Select(pair => pair.Key).Should().Equal(keys);
        ((IDebugTarget)target).MainDisplay.State().Select(pair => pair.Key).Should().Equal(displayKeys);
        ((IDebugTarget)target).Devices.State().Select(pair => pair.Key).Should().Equal(deviceKeys);
        state.Bool("running").Should().BeTrue();
        JsonArray displays = state["displays"] as JsonArray ?? throw new AssertFailedException("No displays.");
        displays.Should().ContainSingle();
        JsonNode main = displays[0] ?? throw new AssertFailedException("No main display.");
        main.ToJsonString().Should().Be("""{"id":"main","name":"Screen","kind":"raster"}""");
    }

    /// <summary>
    ///  The SoftCard's Z80 view's display state is its machine's.
    /// </summary>
    [TestMethod]
    public void SoftCardDisplayStateIsTheMachines()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).DisplayState(running: false).ToJsonString()
            .Should().Be(((IDebugTarget)target).DisplayState(running: false).ToJsonString());
    }

    /// <summary>
    ///  The Apple IIe has one sound output, which the SoftCard's Z80 view shares.
    /// </summary>
    [TestMethod]
    public void AudioHasOneOutputTheSoftCardShares()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        IReadOnlyList<IAudioOutput> audio = ((IDebugTarget)target).Audio;
        audio.Should().ContainSingle();
        audio.Should().BeSameAs(((IDebugTarget)target).Audio, "the list is made once");
        audio[0].Id.Should().Be("main");
        audio[0].Take().Should().BeNull("nothing has run");

        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).Audio.Should().BeSameAs(audio);
    }

    /// <summary>
    ///  The machine's model is its state's, and its sound mode follows the sound request, on the SoftCard's view
    ///  too.
    /// </summary>
    [TestMethod]
    public void ModelAndSoundModeComeFromTheMachineState()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        target.MachineModel.Should().Be(target.MachineState()["model"]?.GetValue<string>()).And.NotBeNullOrEmpty();
        target.MainAudio.Mode.Should().Be("speaker");
        target.Devices.Requests["apple2/sound"](new JsonObject { ["mode"] = "off" });
        target.MainAudio.Mode.Should().Be("off");

        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).MachineModel.Should().Be(target.MachineModel, "the SoftCard is in the same machine");
        softCard.MainAudio.Mode.Should().Be("off");
    }

    /// <summary>
    ///  The Apple-1, with no sound and one model, has neither a sound mode nor a model name.
    /// </summary>
    [TestMethod]
    public void MachineWithoutSoundOrModelsHasNeither()
    {
        using Apple1DebugTarget target = new(new Apple1Machine(new(), Apple1MachineTests.Roms));
        ((IDebugTarget)target).MainAudio.Mode.Should().BeNull();
        ((IDebugTarget)target).MachineModel.Should().BeNull("the Apple-1 has one model");
    }

    // An Apple IIe with blank ROMs.
    private static Apple2Machine Apple2() =>
        new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
}
