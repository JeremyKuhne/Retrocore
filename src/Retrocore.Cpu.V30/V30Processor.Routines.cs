// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    private void RunRoutine()
    {
        switch (_state.Routine)
        {
            case V30Routine.Arithmetic:
                Arithmetic();
                break;
            case V30Routine.ArithmeticAccumulator:
                ArithmeticAccumulator();
                break;
            case V30Routine.ArithmeticImmediate:
                ArithmeticImmediate();
                break;
            case V30Routine.ArithmeticToRegister:
                ArithmeticToRegister();
                break;
            case V30Routine.AsciiAdjust:
                AsciiAdjust();
                break;
            case V30Routine.AsciiAdjustDivide:
                AsciiAdjustDivide();
                break;
            case V30Routine.AsciiAdjustMultiply:
                AsciiAdjustMultiply();
                break;
            case V30Routine.Bit:
                Bit();
                break;
            case V30Routine.Bound:
                Bound();
                break;
            case V30Routine.Breakpoint:
                Breakpoint();
                break;
            case V30Routine.CallFar:
                CallFar();
                break;
            case V30Routine.CallFarOperand:
                CallFarOperand();
                break;
            case V30Routine.CallNative:
            case V30Routine.EnterEmulation:
                EnterEmulation();
                break;
            case V30Routine.CallNear:
                CallNear();
                break;
            case V30Routine.CallOperand:
                CallOperand();
                break;
            case V30Routine.CompareString:
                CompareString();
                break;
            case V30Routine.Count:
                Count();
                break;
            case V30Routine.CountRegister:
                CountRegister();
                break;
            case V30Routine.DecimalAdjust:
                DecimalAdjust();
                break;
            case V30Routine.DecimalString:
                DecimalString();
                break;
            case V30Routine.Divide:
                Divide();
                break;
            case V30Routine.DivideAndSign:
                DivideAndSign();
                break;
            case V30Routine.DivideMagnitudes:
                DivideMagnitudes();
                break;
            case V30Routine.DivideSigned:
                DivideSigned();
                break;
            case V30Routine.EmulationAddPair:
                EmulationAddPair();
                break;
            case V30Routine.EmulationArithmetic:
                EmulationArithmetic();
                break;
            case V30Routine.EmulationArithmeticImmediate:
                EmulationArithmeticImmediate();
                break;
            case V30Routine.EmulationCall:
                EmulationCall();
                break;
            case V30Routine.EmulationCallConditional:
                EmulationCallConditional();
                break;
            case V30Routine.EmulationComplement:
                EmulationComplement();
                break;
            case V30Routine.EmulationCount:
                EmulationCount();
                break;
            case V30Routine.EmulationCountPair:
                EmulationCountPair();
                break;
            case V30Routine.EmulationDecimalAdjust:
                EmulationDecimalAdjust();
                break;
            case V30Routine.EmulationExchange:
                EmulationExchange();
                break;
            case V30Routine.EmulationExchangeStack:
                EmulationExchangeStack();
                break;
            case V30Routine.EmulationInput:
            case V30Routine.Input:
                Input();
                break;
            case V30Routine.EmulationInterrupt:
            case V30Routine.Interrupt:
                RunInterrupt();
                break;
            case V30Routine.EmulationJump:
                EmulationJump();
                break;
            case V30Routine.EmulationJumpConditional:
                EmulationJumpConditional();
                break;
            case V30Routine.EmulationJumpIndirect:
                EmulationJumpIndirect();
                break;
            case V30Routine.EmulationLoadDirect:
                EmulationLoadDirect();
                break;
            case V30Routine.EmulationLoadIndirect:
                EmulationLoadIndirect();
                break;
            case V30Routine.EmulationLoadPair:
                EmulationLoadPair();
                break;
            case V30Routine.EmulationMove:
            case V30Routine.EmulationMoveImmediate:
                EmulationMove();
                break;
            case V30Routine.EmulationOutput:
                EmulationOutput();
                break;
            case V30Routine.EmulationPop:
                EmulationPop();
                break;
            case V30Routine.EmulationPopFlags:
                EmulationPopFlags();
                break;
            case V30Routine.EmulationPush:
                EmulationPush();
                break;
            case V30Routine.EmulationPushFlags:
                EmulationPushFlags();
                break;
            case V30Routine.EmulationRestart:
                EmulationRestart();
                break;
            case V30Routine.EmulationReturn:
                EmulationReturn();
                break;
            case V30Routine.EmulationReturnConditional:
                EmulationReturnConditional();
                break;
            case V30Routine.EmulationRotate:
                EmulationRotate();
                break;
            case V30Routine.EmulationSetStack:
                EmulationSetStack();
                break;
            case V30Routine.EmulationStoreDirect:
                EmulationStoreDirect();
                break;
            case V30Routine.EmulationStoreIndirect:
                EmulationStoreIndirect();
                break;
            case V30Routine.EndRepeat:
                EndRepeat();
                break;
            case V30Routine.EndReturnFar:
                EndReturnFar();
                break;
            case V30Routine.EndReturnFromInterrupt:
                EndReturnFromInterrupt();
                break;
            case V30Routine.Enter:
                Enter();
                break;
            case V30Routine.EnterFrame:
                EnterFrame();
                break;
            case V30Routine.Exchange:
                Exchange();
                break;
            case V30Routine.ExchangeAccumulator:
                ExchangeAccumulator();
                break;
            case V30Routine.ExtendByte:
                ExtendByte();
                break;
            case V30Routine.ExtendWord:
                ExtendWord();
                break;
            case V30Routine.ExtractBits:
                ExtractBits();
                break;
            case V30Routine.InputString:
                InputString();
                break;
            case V30Routine.InputVariable:
                InputVariable();
                break;
            case V30Routine.InsertAndStore:
                InsertAndStore();
                break;
            case V30Routine.InsertBits:
                InsertBits();
                break;
            case V30Routine.InterruptOnOverflow:
                InterruptOnOverflow();
                break;
            case V30Routine.JumpConditional:
                JumpConditional();
                break;
            case V30Routine.JumpCountZero:
                JumpCountZero();
                break;
            case V30Routine.JumpFar:
                JumpFar();
                break;
            case V30Routine.JumpFarOperand:
                JumpFarOperand();
                break;
            case V30Routine.JumpNear:
                JumpNear();
                break;
            case V30Routine.JumpOperand:
                JumpOperand();
                break;
            case V30Routine.JumpShort:
                JumpShort();
                break;
            case V30Routine.Leave:
                Leave();
                break;
            case V30Routine.LeaveEmulation:
                LeaveEmulation();
                break;
            case V30Routine.Load:
                Load();
                break;
            case V30Routine.LoadAddress:
                LoadAddress();
                break;
            case V30Routine.LoadDirect:
                LoadDirect();
                break;
            case V30Routine.LoadFlags:
                LoadFlags();
                break;
            case V30Routine.LoadImmediate:
                LoadImmediate();
                break;
            case V30Routine.LoadPointer:
                LoadPointer();
                break;
            case V30Routine.LoadSegment:
                LoadSegment();
                break;
            case V30Routine.LoadString:
                LoadString();
                break;
            case V30Routine.Loop:
                Loop();
                break;
            case V30Routine.LoopWhile:
                LoopWhile();
                break;
            case V30Routine.Maskable:
                BeginMaskableInterrupt();
                break;
            case V30Routine.MoveString:
                MoveString();
                break;
            case V30Routine.Multiply:
                Multiply();
                break;
            case V30Routine.MultiplyFlags:
                MultiplyFlags();
                break;
            case V30Routine.MultiplyImmediate:
                MultiplyImmediate();
                break;
            case V30Routine.MultiplyMagnitudes:
                MultiplyMagnitudes();
                break;
            case V30Routine.MultiplySigned:
                MultiplySigned();
                break;
            case V30Routine.MultiplySignedFlags:
                MultiplySignedFlags();
                break;
            case V30Routine.Negate:
                Negate();
                break;
            case V30Routine.NonMaskable:
                BeginHardwareInterrupt(NonMaskableType);
                break;
            case V30Routine.Not:
                Not();
                break;
            case V30Routine.Nothing:
                Nothing();
                break;
            case V30Routine.Output:
                Output();
                break;
            case V30Routine.OutputString:
                OutputString();
                break;
            case V30Routine.OutputVariable:
                OutputVariable();
                break;
            case V30Routine.PopAll:
                PopAll();
                break;
            case V30Routine.PopFlags:
                PopFlags();
                break;
            case V30Routine.PopOperand:
                PopOperand();
                break;
            case V30Routine.PopRegister:
                PopRegister();
                break;
            case V30Routine.PopSegment:
                PopSegment();
                break;
            case V30Routine.PushAll:
                PushAll();
                break;
            case V30Routine.PushAllRest:
                PushAllRest();
                break;
            case V30Routine.PushAndJumpFar:
                PushAndJumpFar();
                break;
            case V30Routine.PushByte:
                PushByte();
                break;
            case V30Routine.PushFlags:
                PushFlags();
                break;
            case V30Routine.PushOperand:
                PushOperand();
                break;
            case V30Routine.PushRegister:
                PushRegister();
                break;
            case V30Routine.PushSegment:
                PushSegment();
                break;
            case V30Routine.PushWord:
                PushWord();
                break;
            case V30Routine.RepeatCompareString:
                RepeatCompareString();
                break;
            case V30Routine.RepeatInputString:
                RepeatInputString();
                break;
            case V30Routine.RepeatLoadString:
                RepeatLoadString();
                break;
            case V30Routine.RepeatMoveString:
                RepeatMoveString();
                break;
            case V30Routine.RepeatOutputString:
                RepeatOutputString();
                break;
            case V30Routine.RepeatScanString:
                RepeatScanString();
                break;
            case V30Routine.RepeatStoreString:
                RepeatStoreString();
                break;
            case V30Routine.Return:
                Return();
                break;
            case V30Routine.ReturnAndDrop:
                ReturnAndDrop();
                break;
            case V30Routine.ReturnFar:
                ReturnFar();
                break;
            case V30Routine.ReturnFromInterrupt:
                ReturnFromInterrupt();
                break;
            case V30Routine.RotateDigit:
                RotateDigit();
                break;
            case V30Routine.ScanString:
                ScanString();
                break;
            case V30Routine.ShiftAndStore:
                ShiftAndStore();
                break;
            case V30Routine.ShiftByCount:
            case V30Routine.ShiftImmediate:
                ShiftByCount();
                break;
            case V30Routine.ShiftOnce:
                ShiftOnce();
                break;
            case V30Routine.SoftwareInterrupt:
                SoftwareInterrupt();
                break;
            case V30Routine.Store:
                Store();
                break;
            case V30Routine.StoreDirect:
                StoreDirect();
                break;
            case V30Routine.StoreFlags:
                StoreFlags();
                break;
            case V30Routine.StoreImmediate:
                StoreImmediate();
                break;
            case V30Routine.StoreSegment:
                StoreSegment();
                break;
            case V30Routine.StoreString:
                StoreString();
                break;
            case V30Routine.Test:
                Test();
                break;
            case V30Routine.TestAccumulator:
            case V30Routine.TestImmediate:
                TestImmediate();
                break;
            case V30Routine.Translate:
                Translate();
                break;
            case V30Routine.Trap:
                BeginHardwareInterrupt(TrapType);
                break;
            case V30Routine.Wait:
                Wait();
                break;
            default:
                throw new UnreachableException();
        }
    }
}
