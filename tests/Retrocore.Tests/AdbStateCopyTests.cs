// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Reflection;
using System.Runtime.CompilerServices;
using Retrocore.Cpu.M740;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's keyboard microcontroller goes back to a copy of its state, which must miss nothing.
/// </summary>
[TestClass]
public class AdbStateCopyTests
{
    private const BindingFlags Instance = BindingFlags.Instance | BindingFlags.NonPublic | BindingFlags.Public;

    // What a copy leaves out: what is made once; the keys, which a quiet keyboard has none of;
    // and what is only for running ahead.
    private static readonly string[] s_left =
    [
        "_rom", "_romStart", "_pins", "Processor", "_bus", "_addressMask", "_defaultAddress", "_ticks", "Changing",
        "_ticksPerMicrosecond", "_devices", "_down", "_transitions", "IsAhead", "IsHolding",
        "_strobed", "_glu", "megaII", "bus"
    ];

    /// <summary>
    ///  Every field of the chip, its pins, the bus and the devices is copied, but for the ones listed.
    /// </summary>
    [TestMethod]
    public void EveryFieldIsCopied()
    {
        MegaII megaII = new Apple2gsMachine(Apple2gsRomVersion.Rom01, new byte[0x2_0000]).Bus.MegaII;
        AdbBus bus = new(ticksPerMicrosecond: 14);
        AdbBus otherBus = new(ticksPerMicrosecond: 14);
        AdbMicrocontrollerPins pins = new(megaII, bus);
        AdbMicrocontrollerPins otherPins = new(megaII, otherBus);
        M50740<AdbMicrocontrollerPins> chip = new(new byte[M50740<AdbMicrocontrollerPins>.RomSize], pins);
        M50740<AdbMicrocontrollerPins> otherChip = new(new byte[M50740<AdbMicrocontrollerPins>.RomSize], otherPins);
        AdbKeyboard keyboard = new();
        AdbMouse mouse = new();

        Check(chip, otherChip, chip.CopyFrom).Should().BeGreaterThan(12);
        Check(chip.Processor, otherChip.Processor, chip.Processor.CopyFrom).Should().BeGreaterThan(16);
        Check(pins, otherPins, pins.CopyFrom).Should().BeGreaterThan(2);
        Check(bus, otherBus, bus.CopyFrom).Should().BeGreaterThan(2);
        Check(keyboard, new(), keyboard.CopyFrom).Should().BeGreaterThan(15);
        Check(mouse, new(), mouse.CopyFrom).Should().BeGreaterThan(20);
    }

    // Fills the other's fields, copies them and compares. Returns how many there are.
    private static int Check<T>(T target, T other, Action<T> copy) where T : class
    {
        Random random = new(740);
        List<FieldInfo> fields = [];
        for (Type? type = typeof(T); type is not null && type != typeof(object); type = type.BaseType)
        {
            fields.AddRange(type.GetFields(Instance | BindingFlags.DeclaredOnly).Where(field => !s_left.Contains(Name(field))));
        }

        foreach (FieldInfo field in fields)
        {
            field.SetValue(other, Fill(field.FieldType, field.GetValue(other), random));
        }

        copy(other);
        foreach (FieldInfo field in fields)
        {
            object? copied = field.GetValue(target);
            if (copied is byte[] bytes) { bytes.Should().Equal((byte[]?)field.GetValue(other), Name(field)); }
            else { Equals(copied, field.GetValue(other)).Should().BeTrue(Name(field)); }
        }

        return fields.Count;
    }

    // A property's field is <Name>k__BackingField, and a primary constructor's parameter's <name>P.
    private static string Name(FieldInfo field) =>
        field.Name[0] == '<' ? field.Name[1..field.Name.IndexOf('>')] : field.Name;

    private static object Fill(Type type, object? value, Random random)
    {
        if (type == typeof(bool)) { return value is false; }
        if (value is byte[] bytes)
        {
            random.NextBytes(bytes);
            return bytes;
        }

        if (type.IsEnum) { return Enum.ToObject(type, 1); }
        if (type.IsPrimitive) { return Convert.ChangeType(random.Next(1, 100), type); }

        // A structure of simple fields.
        type.IsValueType.Should().BeTrue($"{type} is filled here or left out");
        object filled = RuntimeHelpers.GetUninitializedObject(type);
        foreach (FieldInfo field in type.GetFields(Instance))
        {
            field.SetValue(filled, Fill(field.FieldType, field.GetValue(filled), random));
        }

        return filled;
    }
}
