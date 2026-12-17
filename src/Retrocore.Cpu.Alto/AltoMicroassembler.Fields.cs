// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoMicroassembler
{
    /// <summary>
    ///  One statement's fields, as its clauses set them.
    /// </summary>
    /// <param name="assembler">The assembler, for its symbols and errors.</param>
    /// <param name="file">The statement's file.</param>
    /// <param name="line">The statement's line.</param>
    private sealed class Fields(AltoMicroassembler assembler, string file, int line)
    {
        private int? _rSelect;
        private int? _aluFunction;
        private int? _busSource;
        private int? _function1;
        private int? _function2;
        private bool _loadT;
        private bool _loadL;
        private int _constant = -1;
        private bool _zero;

        /// <summary>
        ///  Gets the goto clause's label, if there is one.
        /// </summary>
        public string? Goto { get; private set; }

        /// <summary>
        ///  Adds a clause: a goto, a function or an assignment.
        /// </summary>
        /// <param name="clause">The clause, without blanks.</param>
        public void Clause(string clause)
        {
            if (clause.Length == 0)
            {
                Error("An empty clause.");
                return;
            }

            if (clause[0] == ':')
            {
                if (Goto is not null)
                {
                    Error($"A second goto, '{clause}'.");
                }

                Goto = clause[1..];
                return;
            }

            if (clause.Contains('_'))
            {
                Assignment(clause);
                return;
            }

            if (!assembler.TryGetSymbol(clause, out Symbol symbol))
            {
                Error($"'{clause}' is not defined.");
                return;
            }

            int type = symbol.Word1 >> 10;
            int value = symbol.Word1 & 0x3FF;
            switch (type)
            {
                case TypeFunction1:
                    Set(ref _function1, value, "F1");
                    break;
                case TypeFunction2:
                    Set(ref _function2, value, "F2");
                    break;
                case TypeFunction3:
                case TypeEnd:
                    // F3 is only in the debugging RAM, and END is not Mu's.
                    break;
                default:
                    Error($"'{clause}' is not a function.");
                    break;
            }
        }

        /// <summary>
        ///  Gates the statement's constant and makes the microinstruction.
        /// </summary>
        /// <returns>The microinstruction in logical form, NEXT 0.</returns>
        public uint Finish()
        {
            if (_zero && _busSource != AltoBusSource.LoadR)
            {
                // Constant 0, unless loading R already puts 0 on the bus.
                Constant(0);
            }

            if (_constant >= 0)
            {
                if (_function1 is null)
                {
                    _function1 = AltoFunction1.Constant;
                }
                else if (_function2 is null)
                {
                    _function2 = AltoFunction2.Constant;
                }
                else
                {
                    Error("F1 and F2 are both taken, so the constant can't be gated to the bus.");
                }
            }

            return AltoMicroinstruction.Create(
                _rSelect ?? 0,
                _aluFunction ?? 0,
                _busSource ?? 0,
                _function1 ?? 0,
                _function2 ?? 0,
                _loadT,
                _loadL,
                next: 0).Value;
        }

        private void Assignment(string clause)
        {
            string[] parts = clause.Split('_');
            string source = parts[^1];
            if (source.Length == 0)
            {
                Error($"'{clause}' has no source.");
                return;
            }

            int requirements = 0xFFFF;
            for (int i = 0; i < parts.Length - 1; i++)
            {
                if (!Destination(parts[i], ref requirements))
                {
                    return;
                }
            }

            if (assembler.TryGetSymbol(source, out Symbol symbol) && (symbol.Word2 >> 10) != 0)
            {
                int unmet = Unmet(requirements, symbol.Attributes);
                if (unmet == 0)
                {
                    Source(source, symbol);
                    return;
                }

                if (unmet == RequiresAlu && (symbol.Attributes & DefinesBus) != 0)
                {
                    Source(source, symbol);
                    Set(ref _aluFunction, 0, "ALUF");
                    return;
                }
            }

            // A bus source, then an ALU function that defines the ALU output once the bus is defined.
            for (int split = 1; split < source.Length; split++)
            {
                if (assembler.TryGetSymbol(source[..split], out Symbol bus)
                    && (bus.Word2 >> 10) != 0
                    && (bus.Attributes & DefinesBus) != 0
                    && assembler.TryGetSymbol(source[split..], out Symbol alu)
                    && (alu.Word2 >> 10) != 0
                    && (alu.Attributes & DefinesAluWithBus) != 0)
                {
                    if ((requirements & RequiresL) == 0)
                    {
                        Error($"'{source}' does not define L.");
                        return;
                    }

                    Source(source[..split], bus);
                    Source(source[split..], alu);
                    return;
                }
            }

            Error($"'{source}' is not a source for '{clause}'.");
        }

        // The requirements a source's attributes leave unmet.
        private static int Unmet(int requirements, int attributes)
        {
            int unmet = 0;
            if ((requirements & RequiresL) == 0 && (attributes & DefinesL) == 0)
            {
                unmet |= RequiresL;
            }

            if ((requirements & RequiresBus) == 0 && (attributes & DefinesBus) == 0)
            {
                unmet |= RequiresBus;
            }

            if ((requirements & RequiresAlu) == 0 && (attributes & DefinesAlu) == 0)
            {
                unmet |= RequiresAlu;
            }

            return unmet;
        }

        private bool Destination(string name, ref int requirements)
        {
            if (!assembler.TryGetSymbol(name, out Symbol symbol))
            {
                Error($"'{name}' is not defined.");
                return false;
            }

            int type = symbol.Word1 >> 10;
            int value = symbol.Word1 & 0x3FF;
            switch (type)
            {
                case TypeRDestination:
                    if (value >= 0x20)
                    {
                        Set(ref _busSource, AltoBusSource.TaskSpecific4, "BS");
                        Set(ref _rSelect, value - 0x20, "RSELECT");
                    }
                    else
                    {
                        Set(ref _busSource, AltoBusSource.LoadR, "BS");
                        Set(ref _rSelect, value, "RSELECT");
                    }

                    break;
                case TypeFunction1Destination:
                    Set(ref _function1, value, "F1");
                    break;
                case TypeFunction2Destination:
                    Set(ref _function2, value, "F2");
                    break;
                case TypeDataFunction2Destination:
                    Set(ref _function2, value, "F2");
                    Set(ref _busSource, AltoBusSource.LoadR, "BS");
                    Set(ref _rSelect, 0, "RSELECT");
                    break;
                case TypeLDestination:
                    _loadL = true;
                    break;
                case TypeFunction3Destination:
                    break;
                case TypeTDestination:
                    _loadT = true;
                    break;
                case TypeExtendedMar:
                    Set(ref _function1, AltoFunction1.LoadMar, "F1");
                    Set(ref _function2, AltoFunction2.StoreMemoryData, "F2");
                    break;
                default:
                    Error($"'{name}' can't be assigned to.");
                    return false;
            }

            requirements &= symbol.Attributes;
            return true;
        }

        private void Source(string name, Symbol symbol)
        {
            int type = symbol.Word2 >> 10;
            int value = symbol.Word2 & 0x3FF;
            switch (type)
            {
                case TypeRSource:
                    if (value >= 0x20)
                    {
                        Set(ref _busSource, AltoBusSource.TaskSpecific3, "BS");
                        Set(ref _rSelect, value - 0x20, "RSELECT");
                    }
                    else
                    {
                        Set(ref _busSource, AltoBusSource.ReadR, "BS");
                        Set(ref _rSelect, value, "RSELECT");
                    }

                    break;
                case TypeConstant:
                    if (value == 0)
                    {
                        _zero = true;
                    }
                    else
                    {
                        Constant(value);
                    }

                    break;
                case TypeMaskConstant:
                    Set(ref _rSelect, value >> 3, "RSELECT");
                    Set(ref _busSource, value & 7, "BS");
                    break;
                case TypeBusSource:
                    Set(ref _busSource, value, "BS");
                    break;
                case TypeShifter:
                    Set(ref _function1, value, "F1");
                    break;
                case TypeFunction1Source:
                    // The function is the bus's only source.
                    Set(ref _function1, value, "F1");
                    Set(ref _busSource, AltoBusSource.None, "BS");
                    break;
                case TypeDataFunction2Source:
                    Set(ref _function2, value, "F2");
                    Set(ref _busSource, AltoBusSource.ReadR, "BS");
                    Set(ref _rSelect, 0, "RSELECT");
                    break;
                case TypeLSource:
                case TypeFunction3Source:
                    break;
                case TypeAluFunction:
                case TypeTSource:
                    Set(ref _aluFunction, value, "ALUF");
                    break;
                case TypeMagicShifter:
                    Set(ref _function1, value, "F1");
                    Set(ref _function2, AltoFunction2.Magic, "F2");
                    break;
                case TypeFunction2Source:
                    Set(ref _function2, value, "F2");
                    Set(ref _busSource, AltoBusSource.None, "BS");
                    break;
                default:
                    Error($"'{name}' is not a source.");
                    break;
            }
        }

        private void Constant(int address)
        {
            if (_constant >= 0 && _constant != address)
            {
                Error("Two constants in one statement.");
                return;
            }

            _constant = address;
            Set(ref _rSelect, address >> 3, "RSELECT");
            Set(ref _busSource, address & 7, "BS");
        }

        private void Set(ref int? field, int value, string name)
        {
            // A literal symbol's value is 10 bits, wider than any field.
            int largest = name switch
            {
                "RSELECT" => 0x1F,
                "BS" => 7,
                _ => 0xF
            };

            if (value > largest)
            {
                Error($"{Convert.ToString(value, 8)}B is too large for {name}.");
                return;
            }

            if (field is { } existing && existing != value)
            {
                Error($"{name} is both {Convert.ToString(existing, 8)}B and {Convert.ToString(value, 8)}B.");
                return;
            }

            field = value;
        }

        private void Error(string message) => assembler.Error(file, line, message);
    }
}
