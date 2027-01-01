// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Sol;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Tests for the Desktop Sol-20 (85-key) and Sol-10 (70-key) keyboard views, LED states, sticky modifiers,
///  <c>UPPER CASE + REPEAT</c> hardware restart, and Sol-10 numpad suppression.
/// </summary>
[TestClass]
public sealed class DesktopSolKeyboardTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-sol-kbd-").FullName;

    /// <summary>
    ///  Removes temporary ROM files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  The Sol-20 layout has all 85 physical keys (70 main + 15-key keypad); the Sol-10 omits the keypad (70 keys).
    /// </summary>
    [TestMethod]
    public void LayoutHas85KeysForSol20And70KeysForSol10()
    {
        IReadOnlyList<SolKeyCap> sol20 = SolKeyboardView.BuildLayout(includeKeypad: true);
        IReadOnlyList<SolKeyCap> sol10 = SolKeyboardView.BuildLayout(includeKeypad: false);

        sol20.Should().HaveCount(85);
        sol20.Select(cap => cap.Key).Should().OnlyHaveUniqueItems();
        sol20.Where(cap => cap.Key >= SolKey.KeypadMinus).Should().HaveCount(15);

        sol10.Should().HaveCount(70);
        sol10.Select(cap => cap.Key).Should().OnlyHaveUniqueItems();
        sol10.Should().NotContain(cap => cap.Key >= SolKey.KeypadMinus);

        sol10.Where(cap => cap.HasLed).Select(cap => cap.Key)
            .Should().BeEquivalentTo([SolKey.ShiftLock, SolKey.UpperCase, SolKey.Local]);

        sol10.Where(cap => cap.Holdable).Select(cap => cap.Key)
            .Should().BeEquivalentTo(
            [
                SolKey.Control,
                SolKey.RightControl,
                SolKey.Shift,
                SolKey.RightShift,
                SolKey.UpperCase,
                SolKey.Repeat,
                SolKey.Break
            ]);

        // Verify physical row distribution from Fig. 5-1 / photo X-20: 16 + 16 + 16 + 14 + 8 = 70 main keys.
        int[] rowCounts = [.. sol10.GroupBy(cap => cap.Y).OrderBy(group => group.Key).Select(group => group.Count())];
        rowCounts.Should().Equal(16, 16, 16, 14, 8);

        double[] rowYs = [.. sol10.Select(cap => cap.Y).Distinct().Order()];
        sol10.Single(cap => cap.Key == SolKey.LeftBracket).Y.Should().Be(rowYs[0]);
        sol10.Single(cap => cap.Key == SolKey.Backslash).Y.Should().Be(rowYs[0]);
        sol10.Single(cap => cap.Key == SolKey.RightBracket).Y.Should().Be(rowYs[0]);

        SolKeyCap del = sol10.Single(cap => cap.Key == SolKey.Delete);
        del.Y.Should().Be(rowYs[2]);
        del.Top.Should().Be("_");
        del.Bottom.Should().Be("DEL");

        sol20.Single(cap => cap.Key == SolKey.KeypadSlash).Top.Should().Be("÷");
        sol10.Where(cap => cap.Tone == SolKeyTone.White).Select(cap => cap.Key)
            .Should().BeEquivalentTo(
            [
                SolKey.Break,
                SolKey.Load,
                SolKey.UpperCase,
                SolKey.ModeSelect,
                SolKey.Local
            ]);
    }

    /// <summary>
    ///  <see cref="MachineHost"/> exposes Sol keyboard metadata, LED states, key presses, sticky modifiers,
    ///  and <c>UPPER CASE + REPEAT</c> hardware restart.
    /// </summary>
    [TestMethod]
    public void HostPressesKeysReflectsLedsAndDetectsRestart()
    {
        string romDir = WriteSolosDump();
        using MachineHost sol20 = new(new JsonObject
        {
            ["machine"] = "sol",
            ["model"] = "sol20",
            ["romDirectory"] = romDir
        });

        using MachineHost sol10 = new(new JsonObject
        {
            ["machine"] = "sol",
            ["model"] = "sol10",
            ["romDirectory"] = romDir
        });

        sol20.HasSolKeyboard.Should().BeTrue();
        sol20.IsSol20Keyboard.Should().BeTrue();
        sol10.HasSolKeyboard.Should().BeTrue();
        sol10.IsSol20Keyboard.Should().BeFalse();

        // Initially all three indicator LEDs are off.
        sol20.SolKeyboardLeds().Should().Be((false, false, false));

        // Pressing UPPER CASE, SHIFT LOCK, and LOCAL illuminates each indicator LED.
        sol20.PressSolKey(SolKey.UpperCase, down: true).Should().BeFalse();
        sol20.PressSolKey(SolKey.UpperCase, down: false).Should().BeFalse();
        sol20.SolKeyboardLeds().Should().Be((true, false, false));

        sol20.PressSolKey(SolKey.ShiftLock, down: true).Should().BeFalse();
        sol20.PressSolKey(SolKey.ShiftLock, down: false).Should().BeFalse();
        sol20.SolKeyboardLeds().Should().Be((true, true, false));

        sol20.PressSolKey(SolKey.Local, down: true).Should().BeFalse();
        sol20.PressSolKey(SolKey.Local, down: false).Should().BeFalse();
        sol20.SolKeyboardLeds().Should().Be((true, true, true));

        // Pressing SHIFT clears SHIFT LOCK.
        sol20.PressSolKey(SolKey.Shift, down: true).Should().BeFalse();
        sol20.PressSolKey(SolKey.Shift, down: false).Should().BeFalse();
        sol20.SolKeyboardLeds().Should().Be((true, false, true));

        // Holding UPPER CASE and pressing REPEAT triggers the hardware restart.
        sol20.PressSolKey(SolKey.UpperCase, down: true).Should().BeFalse();
        sol20.PressSolKey(SolKey.Repeat, down: true).Should().BeTrue();
        sol20.PressSolKey(SolKey.Repeat, down: true).Should().BeFalse();
        sol20.PressSolKey(SolKey.Repeat, down: false).Should().BeFalse();
        sol20.PressSolKey(SolKey.UpperCase, down: false).Should().BeFalse();
    }

    /// <summary>
    ///  <see cref="ScreenView"/> suppresses physical numpad keys on the 70-key Sol-10 while allowing them on Sol-20.
    /// </summary>
    [TestMethod]
    public void Sol10SuppressesPhysicalNumpadKeysWhileSol20AllowsThem()
    {
        string romDir = WriteSolosDump();
        using MachineHost sol20 = new(new JsonObject
        {
            ["machine"] = "sol",
            ["model"] = "sol20",
            ["romDirectory"] = romDir
        });

        using MachineHost sol10 = new(new JsonObject
        {
            ["machine"] = "sol",
            ["model"] = "sol10",
            ["romDirectory"] = romDir
        });

        PhysicalKey[] numpad =
        [
            PhysicalKey.NumPad0, PhysicalKey.NumPad1, PhysicalKey.NumPad2, PhysicalKey.NumPad3,
            PhysicalKey.NumPad4, PhysicalKey.NumPad5, PhysicalKey.NumPad6, PhysicalKey.NumPad7,
            PhysicalKey.NumPad8, PhysicalKey.NumPad9, PhysicalKey.NumPadDecimal, PhysicalKey.NumPadAdd,
            PhysicalKey.NumPadSubtract, PhysicalKey.NumPadMultiply, PhysicalKey.NumPadDivide, PhysicalKey.NumPadEnter
        ];

        foreach (PhysicalKey key in numpad)
        {
            ScreenView.ShouldIgnoreNumpad(sol10, key).Should().BeTrue(key.ToString());
            ScreenView.ShouldIgnoreNumpad(sol20, key).Should().BeFalse(key.ToString());
        }

        ScreenView.ShouldIgnoreNumpad(sol10, PhysicalKey.Digit5).Should().BeFalse();
        ScreenView.ShouldIgnoreNumpad(sol10, PhysicalKey.A).Should().BeFalse();
    }

    /// <summary>
    ///  The Sol keyboard map produces Table 7-4 special key codes.
    /// </summary>
    /// <param name="key">The Avalonia key.</param>
    /// <param name="expected">The expected Sol key code.</param>
    [TestMethod]
    [DataRow(Key.Enter, 13)]
    [DataRow(Key.Tab, 9)]
    [DataRow(Key.Escape, 27)]
    [DataRow(Key.Back, 127)]
    [DataRow(Key.Delete, 127)]
    [DataRow(Key.Home, 0x8E)]
    [DataRow(Key.End, 0x80)]
    [DataRow(Key.PageUp, 0x8B)]
    [DataRow(Key.Insert, 0x8C)]
    [DataRow(Key.Left, 0x81)]
    [DataRow(Key.Right, 0x93)]
    [DataRow(Key.Up, 0x97)]
    [DataRow(Key.Down, 0x9A)]
    public void SolKeyMapProducesTable74Codes(Key key, int expected) =>
        KeyMap.Code("sol", key, KeyModifiers.None).Should().Be(expected);

    /// <summary>
    ///  <see cref="SolDebugTarget"/> handles <c>retro/key</c> pulses (including <c>SolKey.Break</c> serial pulses)
    ///  and <c>sol/key</c> press/release/query requests.
    /// </summary>
    [TestMethod]
    public void DebugTargetHandlesRetroKeyAndSolKeyRequests()
    {
        string romDir = WriteSolosDump();
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["model"] = "sol20",
            ["romDirectory"] = romDir
        });

        target.MaximumKey.Should().Be((int)SolKey.KeypadPlus);

        // Toggle LOCAL, UPPER CASE, and SHIFT LOCK through retro/key pulses.
        target.Key((int)SolKey.Local).Should().BeTrue();
        target.Machine.Keyboard.Local.Should().BeTrue();
        target.Key((int)SolKey.UpperCase).Should().BeTrue();
        target.Machine.Keyboard.UpperCase.Should().BeTrue();
        target.Key((int)SolKey.ShiftLock).Should().BeTrue();
        target.Machine.Keyboard.ShiftLock.Should().BeTrue();

        // Turn LOCAL off and verify BREAK pulse triggers BreakSent.
        target.Key((int)SolKey.Local).Should().BeTrue();
        target.Machine.Keyboard.Local.Should().BeFalse();

        int breaks = 0;
        target.Machine.Serial.BreakSent = () => breaks++;
        target.Key((int)SolKey.Break).Should().BeTrue();
        breaks.Should().Be(1);
        target.Machine.Keyboard.BreakHeld.Should().BeFalse();

        // Query state via sol/key with no key argument.
        Func<JsonObject, JsonObject> solKey = target.Requests["sol/key"];
        JsonObject state = solKey([]);
        state.String("model").Should().Be("Sol-20");
        state.Bool("upperCase").Should().BeTrue();
        state.Bool("shiftLock").Should().BeTrue();
        state.Bool("local").Should().BeFalse();

        // Hold and release BREAK continuously via sol/key.
        solKey(new JsonObject { ["key"] = (int)SolKey.Break, ["pressed"] = true });
        target.Machine.Keyboard.BreakHeld.Should().BeTrue();
        solKey(new JsonObject { ["key"] = (int)SolKey.Break, ["pressed"] = false });
        target.Machine.Keyboard.BreakHeld.Should().BeFalse();

        // UPPER CASE + REPEAT via sol/key routes through SolDebugTarget.Reset() so TakeResetStop() arms.
        target.RunCycles(20);
        target.TakeResetStop().Should().BeFalse();
        solKey(new JsonObject { ["key"] = (int)SolKey.UpperCase, ["pressed"] = true })
            .Bool("restarted").Should().BeNull();

        solKey(new JsonObject { ["key"] = (int)SolKey.Repeat, ["pressed"] = true })
            .Bool("restarted").Should().BeTrue();

        target.ProgramCounter.Should().Be(0);
        target.TakeResetStop().Should().BeTrue();
        solKey(new JsonObject { ["key"] = (int)SolKey.Repeat, ["pressed"] = false });
        solKey(new JsonObject { ["key"] = (int)SolKey.UpperCase, ["pressed"] = false });
    }

    private string WriteSolosDump()
    {
        byte[] rom = new byte[SolBus.PersonalitySize];
        rom[0] = 0xC3;
        rom[1] = 0x00;
        rom[2] = 0xC0;
        File.WriteAllBytes(Path.Join(_folder, "solos.bin"), rom);
        return _folder;
    }
}
