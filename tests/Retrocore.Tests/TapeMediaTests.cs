// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Desktop;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Altair;
using Retrocore.Media.Atari;
using Retrocore.Media.Commodore;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Recordings as changed tapes, as the media persistence plan's fourth phase has them: a recorder that records to a
///  file writes the file blank as it starts, and what it records is a change to that tape, saved through the host's
///  save steps, kept in the recovery journal at a checkpoint, a stop or a crash, and put back in the next launch. The
///  TRS-80's recorder holds its bits until the motor stops; a snapshot takes the bytes they make without stopping it.
/// </summary>
[TestClass]
public sealed class TapeMediaTests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-tapes-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  A TRS-80's CSAVE caught while its recorder still holds every bit: the tape is changed though no byte is on it
    ///  yet, a checkpoint waits for the recorder and then takes the bytes the bits make, without the recorder letting
    ///  them go, and a session that stops there leaves them in the journal. The next launch puts the tape back changed,
    ///  as far as the recording got, and it saves to the recording's file; the whole recording begins with it.
    /// </summary>
    [TestMethod]
    public void ACsaveStoppedMidRecordingComesBackAsFarAsItGot()
    {
        string id = Id();
        string cas = Path.Join(s_root, $"stopped-{Guid.NewGuid():N}.cas");
        Trs80DebugTarget target = Trs80();
        Trs80CassetteDrive drive = target.Machine.Cassette;
        Type(target.Machine, "10 PRINT \"KEPT\";6*7\r");
        Act(target, drive, "record", At(cas)).Should().BeNull("there is no tape in the recorder");
        File.ReadAllBytes(cas).Should().BeEmpty("the recording's file is written blank as it starts");
        (drive.Media?.Changed).Should().BeFalse("nothing is recorded yet");

        Type(target.Machine, "CSAVE \"K\"\r");
        RunUntil(target.Machine, () => target.Machine.Bus.Cassette.MotorOn, seconds: 5);
        Run(target.Machine, seconds: 1);
        CassetteImage tape = target.Machine.Cassette.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        tape.Bytes.Should().BeEmpty("the recorder holds its bits until the motor stops");
        (drive.Media?.Changed).Should().BeTrue("the recorder heard bits");
        drive.Activity.Should().Be(DeviceActivity.Writing);

        // A snapshot takes the bytes the held bits make, and leaves them held.
        long length = target.Machine.Bus.Cassette.Length;
        byte[] caught = tape.Snapshot().Image.ToArray();
        caught.Length.Should().BeGreaterThan(48, "a second of leader at 500 baud is about 62 bytes");
        tape.Snapshot().Image.ToArray().Should().Equal(caught);
        tape.Bytes.Should().BeEmpty("taking a snapshot does not stop the recorder");
        target.Machine.Bus.Cassette.Length.Should().Be(length);

        // The checkpoint waits for the recorder, then takes the tape as it is, caught mid-write.
        RecoveryJournal journal = Open(id);
        List<JournalDisk> waiting = MediaActions.Journal(target.Devices.Installed, journal, idle: true);
        waiting.Single().Waiting.Should().BeTrue();
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);
        Guid medium = MediaActions.Source(tape)?.Id ?? throw new InvalidOperationException("The tape has no source.");
        (journal.KeptOf(medium)?.MidWrite).Should().BeTrue();

        // The machine carries on and finishes the recording, which begins with what was kept.
        RunUntil(target.Machine, () => !target.Machine.Bus.Cassette.MotorOn, seconds: 30);
        tape.Bytes.Count.Should().BeGreaterThan(caught.Length);
        tape.Bytes.Take(caught.Length).Should().Equal(caught);

        // The next launch puts the tape back, as far as it got, changed against the blank file.
        Trs80DebugTarget next = Trs80();
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
        Trs80CassetteDrive back = next.Machine.Cassette;
        (back.Media?.Changed).Should().BeTrue();
        (back.Media?.Label).Should().Be(cas);
        back.Transport.Mode.Should().Be(TapeMode.Playing, "a recovered tape is there for CLOAD");
        CassetteImage recovered = next.Machine.Cassette.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        recovered.Bytes.Should().Equal(caught);

        (Act(next, back, "save", [])?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(cas).Should().Equal(caught);
        (back.Media?.Changed).Should().BeFalse();
        again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);
        Disks(id).Should().BeEmpty("a saved tape leaves the journal");
    }

    /// <summary>
    ///  A TRS-80 tape saved while its recorder holds bits stays saved when the motor stops and the recorder appends the
    ///  bytes the save took; a byte beyond them, or another, changes it.
    /// </summary>
    [TestMethod]
    public void ATapeSavedMidRecordingStaysSavedWhenTheRecorderLetsGo()
    {
        HoldingRecorder recorder = new() { Bytes = [0x55, 0xA5, 0x42] };
        CassetteImage tape = new() { Recorder = recorder };
        tape.Heard();
        tape.MarkSaved();
        recorder.Bytes = [];
        foreach (byte value in (byte[])[0x55, 0xA5, 0x42]) { tape.Append(value); }
        tape.IsDirty.Should().BeFalse("the save wrote these bytes");
        tape.Append(0x00);
        tape.IsDirty.Should().BeTrue("the save did not write this byte");

        CassetteImage other = new() { Recorder = new HoldingRecorder { Bytes = [0x55, 0xA5] } };
        other.Heard();
        other.MarkSaved();
        other.Recorder = null;
        other.Append(0x55);
        other.Append(0x00);
        other.IsDirty.Should().BeTrue("the save wrote another byte here");

        // A bit heard after the save is a change, whatever bytes it makes.
        CassetteImage heard = new() { Recorder = new HoldingRecorder { Bytes = [0x55] } };
        heard.MarkSaved();
        heard.Heard();
        heard.Append(0x55);
        heard.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  A TRS-80 host that crashes after a checkpoint kept a whole CSAVE leaves it for the next launch, which puts it
    ///  back in the recorder to play: CLOAD reads the program, and RUN runs it.
    /// </summary>
    [TestMethod]
    public void ACsaveKeptByACrashedSessionLoadsAgain()
    {
        string id = Id();
        string cas = Path.Join(s_root, $"crashed-{Guid.NewGuid():N}.cas");
        Trs80DebugTarget target = Trs80();
        Trs80CassetteDrive drive = target.Machine.Cassette;
        Type(target.Machine, "10 PRINT \"BACK\";7*6\r");
        Act(target, drive, "record", At(cas));
        Type(target.Machine, "CSAVE \"B\"\r");
        RunUntil(target.Machine, () => target.Machine.Bus.Cassette.MotorOn, seconds: 5);
        RunUntil(target.Machine, () => !target.Machine.Bus.Cassette.MotorOn, seconds: 30);
        drive.Activity.Should().Be(DeviceActivity.Idle, "a recorder whose motor stopped is between recordings");

        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, idle: true));
        Crash(journal);
        JsonObject offered = Offered(id) ?? throw new InvalidOperationException("A session that did not stop cleanly is offered.");
        (offered["tapes"]?.GetValue<int>()).Should().Be(1, "its notices call the recording a tape");

        Trs80DebugTarget next = Trs80();
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
        (next.Machine.Cassette.Media?.Changed).Should().BeTrue();
        Type(next.Machine, "CLOAD \"B\"\r");
        RunUntil(next.Machine, () => next.Machine.Bus.Cassette.MotorOn, seconds: 5);
        RunUntil(next.Machine, () => !next.Machine.Bus.Cassette.MotorOn, seconds: 30);
        Type(next.Machine, "CLS\r");
        Run(next.Machine, seconds: 0.5);
        Type(next.Machine, "RUN\r");
        Run(next.Machine, seconds: 1);
        Screen(next.Machine).Should().Contain("BACK 42");
        again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);
    }

    /// <summary>
    ///  A TRS-80 recording that cannot be written stays changed in the recorder and in the journal: a read-only file
    ///  answers <c>readOnly</c>, and once the folder went away the save answers <c>conflict</c>, as the blank file went
    ///  with it, and saving there again as agreed fails; the eject still asks, and once the folder is back the
    ///  recording saves.
    /// </summary>
    [TestMethod]
    public void AFailedWriteKeepsTheRecording()
    {
        string id = Id();
        string folder = Path.Join(s_root, $"failing-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string cas = Path.Join(folder, "program.cas");
        Trs80DebugTarget target = Trs80();
        Trs80CassetteDrive drive = target.Machine.Cassette;
        Type(target.Machine, "10 PRINT 1\r");
        Act(target, drive, "record", At(cas));
        Type(target.Machine, "CSAVE \"F\"\r");
        RunUntil(target.Machine, () => target.Machine.Bus.Cassette.MotorOn, seconds: 5);
        RunUntil(target.Machine, () => !target.Machine.Bus.Cassette.MotorOn, seconds: 30);
        CassetteImage tape = target.Machine.Cassette.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        byte[] recorded = tape.ToArray();

        File.SetAttributes(cas, FileAttributes.ReadOnly);
        JsonObject? refused = Act(target, drive, "save", []);
        (refused?.String("outcome")).Should().Be("readOnly");
        (refused?.String("reason")).Should().Be("file");
        File.SetAttributes(cas, FileAttributes.Normal);
        File.ReadAllBytes(cas).Should().BeEmpty();
        (drive.Media?.Changed).Should().BeTrue();

        // The folder goes; saving there again, as agreed, cannot write the file.
        Directory.Delete(folder, recursive: true);
        (Act(target, drive, "save", [])?.String("outcome")).Should().Be("conflict", "the blank file is gone");
        JsonObject again = [];
        again["overwrite"] = new JsonObject { ["sha256"] = null };
        Action save = () => Act(target, drive, "save", again);
        save.Should().Throw<IOException>();
        (drive.Media?.Changed).Should().BeTrue("a failed save leaves the recording changed");
        tape.ToArray().Should().Equal(recorded);

        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal));
        Disks(id).Should().ContainSingle("the journal keeps the recording");
        (Act(target, drive, "eject", [])?.String("outcome")).Should().Be("changed");
        drive.Media.Should().NotBeNull("an eject asks first");

        Directory.CreateDirectory(folder);
        (Act(target, drive, "save", again)?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(cas).Should().Equal(recorded);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal), close: true);
        Disks(id).Should().BeEmpty();
    }

    /// <summary>
    ///  A file written at a TRS-80 recording's path after the recording started is a conflict, whether it replaces the
    ///  blank or appears where the blank was deleted; Overwrite with the file's revision saves over it.
    /// </summary>
    [TestMethod]
    public void AFileWrittenAtTheRecordingsPathIsAConflict()
    {
        string cas = Path.Join(s_root, $"conflict-{Guid.NewGuid():N}.cas");
        Trs80DebugTarget target = Trs80();
        Trs80CassetteDrive drive = target.Machine.Cassette;
        Act(target, drive, "record", At(cas));
        Type(target.Machine, "CSAVE \"C\"\r");
        RunUntil(target.Machine, () => target.Machine.Bus.Cassette.MotorOn, seconds: 5);
        Run(target.Machine, seconds: 0.5);

        File.WriteAllBytes(cas, [1, 2, 3]);
        JsonObject conflict = Act(target, drive, "save", []) ?? throw new InvalidOperationException("No answer.");
        conflict.String("outcome").Should().Be("conflict");
        File.ReadAllBytes(cas).Should().Equal(1, 2, 3);

        File.Delete(cas);
        File.WriteAllBytes(cas, [4, 5]);
        conflict = Act(target, drive, "save", []) ?? throw new InvalidOperationException("No answer.");
        conflict.String("outcome").Should().Be("conflict");
        string current = conflict["current"]?["sha256"]?.GetValue<string>() ?? throw new InvalidOperationException("No revision.");

        JsonObject overwrite = [];
        overwrite["overwrite"] = new JsonObject { ["sha256"] = current };
        (Act(target, drive, "save", overwrite)?.String("outcome")).Should().Be("saved");
        byte[] saved = File.ReadAllBytes(cas);
        saved.Length.Should().BeGreaterThan(16, "the half second of leader recorded so far is saved");
        In(target.Machine.Cassette.Tape).Bytes.Should().BeEmpty("saving does not stop the recorder");
    }

    /// <summary>
    ///  Recording to an occupied path asks to replace the revision the person saw before it asks about the changed
    ///  tape in the recorder. Without that answer, neither the file nor the tape and its Undo changes.
    /// </summary>
    [TestMethod]
    public void RecordingToAnOccupiedPathNeedsReplaceConsentBeforeDetaching()
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string current = Path.Join(s_root, $"current-{Guid.NewGuid():N}.tap");
        string chosen = Path.Join(s_root, $"chosen-{Guid.NewGuid():N}.tap");
        Act(target, drive, "record", At(current));
        Send(target, "HI");
        AltairTape tape = drive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        byte[] original = [9, 8, 7];
        File.WriteAllBytes(chosen, original);
        KeptDisk? undo = MediaActions.Undoable(drive);
        JsonObject request = [];
        request["path"] = chosen;

        JsonObject refused = Act(target, drive, "record", request) ?? throw new AssertFailedException("No conflict was returned.");

        refused.String("outcome").Should().Be("conflict");
        refused["baseline"].Should().BeNull();
        string revision = refused["current"]?["sha256"]?.GetValue<string>() ?? throw new AssertFailedException("No revision was returned.");
        revision.Should().Be(FileRevision.Read(chosen)?.Sha256);

        request["new"] = true;
        request["overwrite"] = new JsonObject { ["sha256"] = revision };
        Action create = () => Act(target, drive, "record", request);
        create.Should().Throw<IOException>().WithMessage("*already exists*");

        File.ReadAllBytes(chosen).Should().Equal(original);
        drive.Tape.Should().BeSameAs(tape);
        drive.Media?.Label.Should().Be(current);
        MediaActions.Undoable(drive).Should().BeSameAs(undo);
    }

    /// <summary>
    ///  A recording destination accepted by hash must still exist at the atomic write; if it is deleted after the
    ///  conflict check, no new file is made and the recording kept for recovery stays usable.
    /// </summary>
    [TestMethod]
    public void AnAcceptedRecordingDestinationCannotBeRecreatedAfterDeletion()
    {
        string id = Id();
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string current = Path.Join(s_root, $"kept-{Guid.NewGuid():N}.tap");
        Act(target, drive, "record", At(current));
        Send(target, "RECOVERY");
        AltairTape recording = drive.Tape ?? throw new InvalidOperationException("The recorder is empty.");

        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);

        string chosen = Path.Join(s_root, $"deleted-{Guid.NewGuid():N}.tap");
        byte[] original = [9, 8, 7];
        File.WriteAllBytes(chosen, original);
        JsonObject request = At(chosen);
        JsonObject conflict = Act(target, drive, "record", request) ?? throw new AssertFailedException("No conflict was returned.");
        request["overwrite"] = new JsonObject { ["sha256"] = conflict["current"]?["sha256"]?.GetValue<string>() };
        request["discards"] = new JsonArray(new JsonObject
        {
            ["device"] = drive.Id,
            ["generation"] = drive.MountGeneration
        });

        Action write = () => MediaActions.Device(drive, "record", request, (action, args) =>
        {
            File.Delete(chosen);
            target.DeviceAction(drive, action, args);
        });

        write.Should().Throw<IOException>().WithMessage("*changed*");
        File.Exists(chosen).Should().BeFalse("authorization for an occupied revision cannot create an absent file");
        drive.Tape.Should().BeSameAs(recording);
        drive.Media?.Label.Should().Be(current);

        AltairDebugTarget recovered = Altair();
        RecoveryJournal again = Open(id);
        MediaActions.Recover(recovered.Devices.Installed, again).Should().BeEmpty();
        AltairCassette back = recovered.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        (back.Media?.Label).Should().Be(current);
        back.Tape.Should().NotBeNull();
        again.Commit(MediaActions.Journal(recovered.Devices.Installed, again), close: true);
    }

    /// <summary>
    ///  Replacing a file the person accepted writes to that selected path, and an absent destination needs no prompt.
    /// </summary>
    [TestMethod]
    public void RecordingCanReplaceTheAcceptedRevisionAndCreateAnAbsentFile()
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string chosen = Path.Join(s_root, $"replace-{Guid.NewGuid():N}.tap");
        File.WriteAllBytes(chosen, [9, 8, 7]);
        JsonObject replace = At(chosen);

        JsonObject conflict = Act(target, drive, "record", replace) ?? throw new AssertFailedException("No conflict was returned.");
        conflict.String("outcome").Should().Be("conflict");
        string displayed = conflict["current"]?["sha256"]?.GetValue<string>() ?? throw new AssertFailedException("No displayed revision.");
        replace["overwrite"] = new JsonObject { ["sha256"] = displayed };

        Act(target, drive, "record", replace).Should().BeNull("the accepted path is now the tape's image");
        drive.Media?.Label.Should().Be(chosen);
        drive.Transport.Mode.Should().Be(TapeMode.Recording);
        File.ReadAllBytes(chosen).Should().BeEmpty();

        string absent = Path.Join(s_root, $"absent-{Guid.NewGuid():N}.tap");
        Act(target, drive, "record", At(absent)).Should().BeNull();
        drive.Media?.Label.Should().Be(absent);
        File.Exists(absent).Should().BeTrue();
    }

    /// <summary>
    ///  Desktop's recording picker keeps the generation it displayed, so a tape mounted while the picker was open makes
    ///  the initial recording request fail before it writes to the selected path.
    /// </summary>
    [TestMethod]
    public void ADesktopRecordRequestRejectsATapeMountedDuringThePicker()
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        Act(target, drive, "record", At(Path.Join(s_root, $"shown-{Guid.NewGuid():N}.tap")));
        DeviceState shown = DeviceState.Of(drive);
        string chosen = Path.Join(s_root, $"desktop-record-{Guid.NewGuid():N}.tap");
        JsonObject request = MachinePane.RecordRequest(shown, chosen);

        string other = Path.Join(s_root, $"other-{Guid.NewGuid():N}.tap");
        Act(target, drive, "record", At(other));

        Action record = () => Act(target, drive, "record", request);
        record.Should().Throw<InvalidOperationException>().WithMessage("*Another tape went in*");
        File.Exists(chosen).Should().BeFalse();
        drive.Media?.Label.Should().Be(other);
    }

    /// <summary>
    ///  A file that appears after the absent-path check is not authorized by reading its revision at write time.
    /// </summary>
    [TestMethod]
    public void FileAppearingBeforeRecordingWriteIsNotSilentlyAuthorized()
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string chosen = Path.Join(s_root, $"raced-{Guid.NewGuid():N}.tap");
        JsonObject args = At(chosen);
        Action<string, JsonObject> machine = (action, request) =>
        {
            target.DeviceAction(drive, action, request);
        };

        JsonObject? checkedPath = MediaActions.Device(drive, "record", args, machine);
        checkedPath.Should().BeNull("the destination does not exist yet");
        byte[] appeared = [4, 5, 6];
        File.WriteAllBytes(chosen, appeared);

        Action write = () => target.DeviceAction(drive, "record", args);
        write.Should().Throw<IOException>();
        File.ReadAllBytes(chosen).Should().Equal(appeared);
        drive.Media.Should().BeNull();
    }

    /// <summary>
    ///  An Altair recording stopped and crashed with: the bytes the 88-ACR sent are a changed tape, kept at a stop and
    ///  after a crash, put back in the next launch's recorder to play, and saved to the recording's TAP file. A
    ///  read-only file is refused and leaves it changed, and a file written at its path meanwhile is a conflict.
    /// </summary>
    [TestMethod]
    public void AnAltairRecordingIsAChangedTape()
    {
        string id = Id();
        string tap = Path.Join(s_root, $"altair-{Guid.NewGuid():N}.tap");
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        Act(target, drive, "record", At(tap));
        File.ReadAllBytes(tap).Should().BeEmpty();
        Send(target, "HI");
        (drive.Media?.Changed).Should().BeTrue();
        drive.Activity.Should().Be(DeviceActivity.Writing, "a recorder records from the moment the tape goes in");

        // Stopped: the last checkpoint keeps it, and the next launch puts it back to play.
        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);
        AltairDebugTarget next = Altair();
        AltairCassette back = next.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
        (back.Media?.Changed).Should().BeTrue();
        back.Transport.Mode.Should().Be(TapeMode.Playing);
        In(back.Tape).ToArray().Should().Equal("HI"u8.ToArray());

        // A file written at its path meanwhile is a conflict; a read-only file is refused.
        File.WriteAllBytes(tap, [9]);
        (Act(next, back, "save", [])?.String("outcome")).Should().Be("conflict");
        File.WriteAllBytes(tap, []);
        File.SetAttributes(tap, FileAttributes.ReadOnly);
        (Act(next, back, "save", [])?.String("outcome")).Should().Be("readOnly");
        File.SetAttributes(tap, FileAttributes.Normal);
        (back.Media?.Changed).Should().BeTrue();

        // Crashed: a checkpoint keeps it, and the launch after puts it back once more.
        again.Commit(MediaActions.Journal(next.Devices.Installed, again));
        Crash(again);
        AltairDebugTarget last = Altair();
        RecoveryJournal third = Open(id);
        MediaActions.Recover(last.Devices.Installed, third).Should().BeEmpty();
        AltairCassette kept = last.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        In(kept.Tape).ToArray().Should().Equal("HI"u8.ToArray());
        MediaSaved(last, kept).Should().Be("saved");
        File.ReadAllBytes(tap).Should().Equal("HI"u8.ToArray());
        third.Commit(MediaActions.Journal(last.Devices.Installed, third), close: true);
        Disks(id).Should().BeEmpty();
    }

    /// <summary>
    ///  An Apple-1 recording is kept as its half cycles, exactly, and saves as a WAV file with a note that each change of
    ///  level moves to its sample, which leaves it saved, as the ACI reads it the same.
    /// </summary>
    [TestMethod]
    public void AnApple1RecordingIsKeptAsItsHalfCycles()
    {
        string id = Id();
        string wav = Path.Join(s_root, $"apple1-{Guid.NewGuid():N}.wav");
        Apple1DebugTarget target = Apple1DebugTarget.Launch([]);
        Apple1CassetteDrive drive = target.Machine.CassetteDrive ?? throw new InvalidOperationException("No cassette interface.");
        Act(target, drive, "record", At(wav));
        Apple1Tape.FromWave(File.ReadAllBytes(wav)).HalfCycles.Should().BeEmpty("the file is written blank");
        Apple1Tape tape = drive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        Apple1Tape.FromData([0x12, 0x34]).HalfCycles.ToList().ForEach(half => tape.Add(half));
        (drive.Media?.Changed).Should().BeTrue();

        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);
        Apple1DebugTarget next = Apple1DebugTarget.Launch([]);
        Apple1CassetteDrive back = next.Machine.CassetteDrive ?? throw new InvalidOperationException("No cassette interface.");
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
        In(back.Tape).HalfCycles.Should().Equal(tape.HalfCycles, "the journal keeps the half cycles themselves");

        JsonObject saved = Act(next, back, "save", []) ?? throw new InvalidOperationException("No answer.");
        saved.String("outcome").Should().Be("saved");
        (saved["notes"]?.AsArray()).Should().ContainSingle();
        saved["losses"].Should().BeNull();
        (back.Media?.Changed).Should().BeFalse("a WAV file is read back the same");
        Apple1Tape.FromWave(File.ReadAllBytes(wav)).HalfCycles.Count.Should().BeInRange(tape.HalfCycles.Count - 2, tape.HalfCycles.Count + 1);
        again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);
    }

    /// <summary>
    ///  A Model 100 recording is kept as its starting level and half cycles and comes back in the next launch; the
    ///  session's end writes the RAM image and not the recording.
    /// </summary>
    [TestMethod]
    public void AModel100RecordingIsKeptAndNotWrittenAtTheEnd()
    {
        string id = Id();
        string folder = Path.Join(s_root, $"model100-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string wav = Path.Join(folder, "rec.wav");
        Trs80Model100DebugTarget target = Model100(Path.Join(folder, "m100.ram"));
        Trs80Model100CassetteDrive drive = target.Machine.Bus.CassetteDrive;
        Act(target, drive, "record", At(wav));
        byte[] blank = File.ReadAllBytes(wav);
        Trs80Model100Cassette cassette = target.Machine.Bus.Cassette;
        bool level = false;
        for (int change = 0; change < 6; change++)
        {
            level = !level;
            for (int cycle = 0; cycle < 500; cycle++) { cassette.Tick(motor: true, output: level); }
        }

        cassette.Tick(motor: false, output: level);
        (drive.Media?.Changed).Should().BeTrue();
        target.SaveRecordings();
        File.ReadAllBytes(wav).Should().Equal(blank, "the session's end writes the RAM image alone");
        File.Exists(Path.Join(folder, "m100.ram")).Should().BeTrue();

        Trs80Model100Tape tape = target.Machine.Bus.CassetteDrive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);
        Trs80Model100DebugTarget next = Model100(Path.Join(folder, "m100.ram"));
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
        Trs80Model100Tape back = next.Machine.Bus.CassetteDrive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        back.StartsHigh.Should().Be(tape.StartsHigh);
        back.HalfCycles.Should().Equal(tape.HalfCycles);
        (Act(next, next.Machine.Bus.CassetteDrive, "save", [])?.String("outcome")).Should().Be("saved");
        Trs80Model100Tape.FromWave(File.ReadAllBytes(wav)).HalfCycles.Should().NotBeEmpty();
        again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);
    }

    /// <summary>
    ///  A Model 100 tape inserted from a .BA file is the file's CSAVE blocks and shows as BA; it saves as the file
    ///  again, as WAV, and not as a .DO it does not hold. A recording saves as the .BA file on it, each other file a
    ///  loss to accept.
    /// </summary>
    [TestMethod]
    public void AModel100FileIsATape()
    {
        string folder = Path.Join(s_root, $"model100-files-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        byte[] program = [0x05, 0x80, 0x0A, 0x00, 0x8E, 0x00, 0x00, 0x00];
        string ba = Path.Join(folder, "prog.ba");
        File.WriteAllBytes(ba, program);
        Trs80Model100DebugTarget target = Model100(Path.Join(folder, "m100.ram"));
        Trs80Model100CassetteDrive drive = target.Machine.Bus.CassetteDrive;
        Act(target, drive, "insert", At(ba));
        (drive.Media?.Format).Should().Be("BA");
        Trs80Model100Tape tape = drive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        Trs80Model100TapeFile inserted = Trs80Model100TapeFiles.FromTape(tape).Should().ContainSingle().Subject;
        (inserted.Name, inserted.Extension).Should().Be(("PROG", "BA"));
        inserted.Bytes.Should().Equal(program);

        (Act(target, drive, "save", [])?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(ba).Should().Equal(program);
        string copy = Path.Join(folder, "copy.ba");
        (Act(target, drive, "save", To(copy))?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(copy).Should().Equal(program);
        string wav = Path.Join(folder, "copy.wav");
        (Act(target, drive, "save", To(wav))?.String("outcome")).Should().Be("saved");
        Trs80Model100Tape fromWave = Trs80Model100Tape.FromWave(File.ReadAllBytes(wav));
        Trs80Model100TapeFiles.FromTape(fromWave).Should().ContainSingle().Subject.Bytes.Should().Equal(program);
        Action text = () => Act(target, drive, "save", To(Path.Join(folder, "copy.do")));
        text.Should().Throw<ArgumentException>().WithMessage("*no .DO file, only PROG.BA*");

        // A recording of two files: the .BA file saves with the other as a loss.
        Trs80Model100TapeFile[] files = [new("NOTE", "DO", [.. "HI\r\n"u8, 0x1A]), new("PROG", "BA", program)];
        Trs80Model100Tape recording = Trs80Model100TapeFiles.ToTape(files);
        drive.Eject();
        drive.Record(recording, Path.Join(folder, "rec.wav"));
        string saved = Path.Join(folder, "rec.ba");
        JsonObject losses = Act(target, drive, "save", To(saved)) ?? throw new InvalidOperationException("No answer.");
        losses.String("outcome").Should().Be("losses");
        string?[] said = [.. (losses["losses"] as JsonArray ?? []).Select(loss => loss?.GetValue<string>())];
        said.Should().HaveCount(2);
        said[0].Should().Contain("tape is not kept");
        said[1].Should().Contain("NOTE.DO");
        JsonObject accept = To(saved);
        accept["acceptLosses"] = true;
        (Act(target, drive, "save", accept)?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(saved).Should().Equal(program);
        (drive.Media?.Format).Should().Be("BA", "the recording now comes from its .BA file");

        // A recording is a WAV file: Record offers only WAV, and refuses a .BA.
        drive.Info.RecordFormats.Should().Equal(["wav"]);
        (DeviceJson.Write(drive)["recordFormats"] as JsonArray)?.Select(format => format?.GetValue<string>()).Should().Equal(["wav"]);
        Action record = () => target.DeviceAction(drive, "record", At(Path.Join(folder, "new.ba")));
        record.Should().Throw<ArgumentException>().WithMessage("*.wav*Save As*");

        // A file's name longer than a tape's is cut to six characters.
        string longer = Path.Join(folder, "adventure.ba");
        File.WriteAllBytes(longer, program);
        drive.Eject();
        Act(target, drive, "insert", At(longer));
        Trs80Model100Tape named = drive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        Trs80Model100TapeFiles.FromTape(named).Should().ContainSingle().Subject.Name.Should().Be("ADVENT");
    }

    /// <summary>
    ///  The tape in a Model 100's recorder opens as its recording, though it came from a .BA file, and one changed beside
    ///  the machine goes in its place, at its start, still the tape of its own file.
    /// </summary>
    [TestMethod]
    public void AModel100TapeIsChangedInItsRecorder()
    {
        string folder = Path.Join(s_root, $"model100-rewrite-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        string path = Path.Join(folder, "prog.ba");
        File.WriteAllBytes(path, [0x05, 0x80, 0x0A, 0x00, 0x8E, 0x00, 0x00, 0x00]);
        Trs80Model100DebugTarget target = Model100(Path.Join(folder, "m100.ram"));
        Trs80Model100CassetteDrive drive = target.Machine.Bus.CassetteDrive;
        Act(target, drive, "insert", At(path));
        DriveImage read = Image(drive);
        read.Extension.Should().Be("wav");
        read.IsWhole.Should().BeTrue();
        ITapeVolume volume = TapeOf(read);
        volume.List().Should().ContainSingle().Subject.Name.Should().Be("PROG.BA");
        byte[] changed = volume.Rename("PROG.BA", "GAME.BA");

        Rewrite(target, drive, changed, read, path).String("outcome").Should().Be("rewritten");
        drive.Media.Should().Match<MediaState>(media => media.Label == path && media.Changed);
        drive.Transport.Position.Should().Be(0);
        Trs80Model100TapeFiles.FromTape(In(drive.Tape)).Should().ContainSingle().Subject.Name.Should().Be("GAME");

        // One that is being recorded is the machine's to write.
        drive.Eject();
        drive.Record(Trs80Model100TapeFiles.ToTape([new("NOTE", "DO", [.. "HI\r\n"u8, 0x1A])]), path);
        DriveImage recording = Image(drive);
        Action record = () => Rewrite(target, drive, recording.Bytes, recording, path);
        record.Should().Throw<IOException>().WithMessage("*is being recorded*");
    }

    /// <summary>
    ///  The tape in a TRS-80's recorder is changed beside the machine, but not while the machine plays it, and the machine
    ///  loads the changed one.
    /// </summary>
    [TestMethod]
    public void ATrs80TapeIsChangedInItsRecorder()
    {
        string path = Path.Join(s_root, $"rewrite-{Guid.NewGuid():N}.cas");
        using Trs80DebugTarget target = Trs80();
        Trs80Machine machine = target.Machine;
        Trs80CassetteDrive drive = machine.Cassette;
        Act(target, drive, "record", At(path));
        Type(machine, "10 PRINT 6*7\rCSAVE\"A\"\r");
        RunUntil(machine, () => drive.Transport is { Motor: false, Length: > 0 }, 30);
        MediaSaved(target, drive).Should().Be("saved");
        Act(target, drive, "insert", At(path));

        DriveImage read = Image(drive);
        read.Bytes.Should().Equal(File.ReadAllBytes(path));
        ITapeVolume volume = TapeOf(read);
        byte[] changed = volume.Rename(volume.List().Should().ContainSingle().Subject.Name, "B");

        Type(machine, "NEW\r");
        Run(machine, 1);
        Type(machine, "CLOAD\"B\"\r");
        RunUntil(machine, () => drive.Transport is { Motor: true, Position: > 0 }, 10);
        Action playing = () => Rewrite(target, drive, changed, read, path);
        playing.Should().Throw<IOException>().WithMessage("*is playing the tape*");
        RunUntil(machine, () => drive.Transport.Position == drive.Transport.Length, 60);

        // Still looking for B, at the end of the tape with A: it is on the one that takes its place.
        Rewrite(target, drive, changed, read, path).String("outcome").Should().Be("rewritten");
        RunUntil(machine, () => !drive.Transport.Motor, 60);
        Type(machine, "RUN\r");
        Run(machine, 1);
        Screen(machine).Should().Contain(" 42 ");
        File.ReadAllBytes(path).Should().Equal(read.Bytes, "nothing is saved yet");
    }

    /// <summary>
    ///  A Color Computer's tape opens as its bytes, though it is saved as sound, and one read from sound has no files to
    ///  open, nor has another machine's.
    /// </summary>
    [TestMethod]
    public void AColorComputerTapeIsChangedInItsRecorder()
    {
        string path = Path.Join(s_root, $"rewrite-{Guid.NewGuid():N}.cas");
        File.WriteAllBytes(path, CocoTape.Write("ONE", 0x3000, [1, 2, 3], 0x3000));
        CocoDebugTarget target = CocoDebugTarget.Launch([]);
        CocoCassetteDrive drive = target.Devices.Installed.OfType<CocoCassetteDrive>().Single();
        DeviceState.Of(drive).CanBrowse.Should().BeFalse("the recorder is empty");
        Act(target, drive, "insert", At(path));
        string wave = Path.ChangeExtension(path, ".wav");
        JsonObject sound = To(wave);
        sound["acceptLosses"] = true;
        (Act(target, drive, "save", sound)?.String("outcome")).Should().Be("saved");

        DeviceState.Of(drive).CanBrowse.Should().BeTrue();
        DriveImage read = Image(drive);
        read.Extension.Should().Be("cas");
        byte[] changed = TapeOf(read).Rename("ONE", "TWO");
        Rewrite(target, drive, changed, read, wave).String("outcome").Should().Be("rewritten");
        CocoTape.ReadFiles(Image(drive).Bytes).Should().ContainSingle().Subject.Name.Should().Be("TWO");
        drive.Media.Should().Match<MediaState>(media => media.Label == wave && media.Changed);

        JsonObject insert = At(wave);
        insert["discard"] = true;
        Act(target, drive, "insert", insert);
        drive.Recording.Should().NotBeNull();
        DeviceState.Of(drive).CanBrowse.Should().BeFalse("its files are not read from sound yet");
    }

    /// <summary>
    ///  The tape in a Commodore's Datasette is changed there, and is still its own image's.
    /// </summary>
    [TestMethod]
    public void ACommodoreTapeIsChangedInItsDatasette()
    {
        string path = Path.Join(s_root, $"rewrite-{Guid.NewGuid():N}.tap");
        File.WriteAllBytes(path, TapFormat.Write(CommodoreTapeBuilder.FromPrg("ONE", [1, 8, 0, 0]).Pulses, TapFormat.C64Machine));
        using C64DebugTarget target = C64DebugTarget.Launch(new()
        {
            ["cassette"] = path, ["roms"] = "sdk", ["sdkRoms"] = Path.Join(BasicNames.Inputs, "Pet", "C64"),
            ["controllers"] = false, ["sound"] = "off"
        });

        CommodoreDatasette deck = target.Machine.Cassette;
        DeviceState.Of(deck).CanBrowse.Should().BeTrue();
        DriveImage read = Image(deck);
        (read.Extension, read.IsWhole).Should().Be(("tap", true));
        byte[] changed = TapeOf(read).Rename("ONE", "TWO");
        Rewrite(target, deck, changed, read, path).String("outcome").Should().Be("rewritten");
        TapeOf(Image(deck)).List().Should().ContainSingle().Which.Name.Should().Be("TWO");
        deck.Media.Should().Match<MediaState>(media => media.Label == path && media.Changed);

        // A T64 has no pulses to change, so the tape that was made of it is.
        string programs = Path.ChangeExtension(path, ".t64");
        File.WriteAllBytes(programs, T64Format.Write([new([.. "ONE             "u8], 0x0801, [0, 0])], []));
        CommodoreTapeMedia.Insert(deck, programs);
        read = Image(deck);
        (read.Extension, read.IsWhole).Should().Be(("tap", true));
        TapeOf(read).List().Should().ContainSingle().Which.Name.Should().Be("ONE");
    }

    /// <summary>
    ///  A tape in a BBC Micro's and an Atari's recorder is changed there, and is still its own image's.
    /// </summary>
    [TestMethod]
    public void AnAcornAndAnAtariTapeAreChangedInTheirRecorders()
    {
        BbcMachine bbc = new(new BbcRoms(new byte[0x4000], new byte[960]));
        using BbcDebugTarget acorn = new(bbc);
        bbc.Cassette.Insert(UefFormat.Read(NewImage.Create(NewImage.Tapes.Single(kind => kind.Id == "tape-bbc"), ".uef")), "blank.uef");
        IDevice deck = acorn.Devices.Installed.Single(device => device.Kind == DeviceKind.TapeDrive);
        DriveImage read = Changed(acorn, deck, "blank.uef");
        read.Extension.Should().Be("uef");
        TapeOf(read).List().Should().ContainSingle().Which.Name.Should().Be("ONE");

        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]));
        using AtariDebugTarget atari = new(machine);
        machine.Cassette.Insert(new AtariTape(), "blank.cas");
        deck = atari.Devices.Installed.Single(device => device.Kind == DeviceKind.TapeDrive);
        read = Changed(atari, deck, "blank.cas");
        read.Extension.Should().Be("cas");
        TapeOf(read).List().Should().ContainSingle().Which.Name.Should().Be("DATA");

        static DriveImage Changed(IDebugTarget target, IDevice drive, string label)
        {
            DeviceState.Of(drive).CanBrowse.Should().BeTrue();
            DriveImage from = Image(drive);
            from.IsWhole.Should().BeTrue();
            byte[] changed = TapeOf(from).Write("ONE", [1, 2, 3]);
            Rewrite(target, drive, changed, from, label).String("outcome").Should().Be("rewritten");
            drive.Media.Should().Match<MediaState>(media => media.Label == label && media.Changed);
            return Image(drive);
        }
    }

    /// <summary>
    ///  A tape in an Altair's and an Apple-1's recorder is changed there.
    /// </summary>
    [TestMethod]
    public void AnAltairAndAnApple1TapeAreChangedInTheirRecorders()
    {
        AltairDebugTarget altair = Altair();
        AltairCassette deck = altair.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        byte[] saved = Convert.FromHexString(AltairBasicTests.Tape);
        deck.Play(saved, "program.tap");
        Changed(altair, deck, "program.tap", saved.AsSpan(4)).List().Select(file => file.Name).Should().Equal("P", "Q");

        Apple1DebugTarget apple = Apple1DebugTarget.Launch([]);
        Apple1CassetteDrive drive = apple.Machine.CassetteDrive ?? throw new InvalidOperationException("No cassette interface.");
        drive.Play(Apple1Tape.FromData([0x12, 0x34]), "data.wav");
        ITapeVolume tape = Changed(apple, drive, "data.wav", [5, 6, 7]);
        tape.List().Should().HaveCount(2);
        tape.Read(tape.List()[1].Path).Should().Equal(5, 6, 7);

        static ITapeVolume Changed(IDebugTarget target, IDevice drive, string label, ReadOnlySpan<byte> contents)
        {
            DeviceState.Of(drive).CanBrowse.Should().BeTrue();
            DriveImage from = Image(drive);
            from.IsWhole.Should().BeTrue();
            Rewrite(target, drive, TapeOf(from).Write("Q", contents), from, label).String("outcome").Should().Be("rewritten");
            return TapeOf(Image(drive));
        }
    }

    /// <summary>
    ///  A Model 100 recording saved as a .BA file, which keeps only its program, stays changed and is kept by the
    ///  recovery journal with that file's format and codec, so the next launch's save asks again.
    /// </summary>
    [TestMethod]
    public void AModel100RecordingSavedAsAFileIsKept()
    {
        string id = Id();
        string folder = Path.Join(s_root, $"model100-kept-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        byte[] program = [0x05, 0x80, 0x0A, 0x00, 0x8E, 0x00, 0x00, 0x00];
        Trs80Model100DebugTarget target = Model100(Path.Join(folder, "m100.ram"));
        Trs80Model100CassetteDrive drive = target.Machine.Bus.CassetteDrive;
        Trs80Model100TapeFile[] files = [new("PROG", "BA", program), new("NOTE", "DO", [.. "HI\r\n"u8, 0x1A])];
        drive.Record(Trs80Model100TapeFiles.ToTape(files), Path.Join(folder, "rec.wav"));
        drive.Tape?.MarkChanged();
        string saved = Path.Join(folder, "rec.ba");
        JsonObject accept = To(saved);
        accept["acceptLosses"] = true;
        (Act(target, drive, "save", accept)?.String("outcome")).Should().Be("saved");

        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);
        Trs80Model100DebugTarget next = Model100(Path.Join(folder, "m100.ram"));
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
        Trs80Model100CassetteDrive back = next.Machine.Bus.CassetteDrive;
        (back.Media?.Format).Should().Be("BA");
        (back.Media?.Changed).Should().BeTrue("a lossy save leaves the recording changed");
        (Act(next, back, "save", [])?.String("outcome")).Should().Be("losses", "the .BA file's codec came back");
        again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);
    }

    /// <summary>
    ///  A blank Altair tape is a recording to a new TAP file, which the recorder records onto at once. A changed tape
    ///  in the recorder is asked about first and kept for Undo once the blank is in; a file already at the path is not
    ///  written over, and the tape in the recorder stays.
    /// </summary>
    [TestMethod]
    public void ABlankTapeIsARecordingToANewFile()
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        DeviceJson.Write(drive).Array("blanks")?.OfType<JsonObject>().Select(blank => blank.String("id")).Should().Equal("tape");
        Act(target, drive, "record", At(Path.Join(s_root, $"first-{Guid.NewGuid():N}.tap")));
        Send(target, "HI");
        AltairTape changed = drive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        (drive.Media?.Changed).Should().BeTrue();

        string blank = Path.Join(s_root, $"blank-{Guid.NewGuid():N}.tap");
        JsonObject args = BlankTape(drive, blank);
        (Act(target, drive, "createBlank", args)?.String("outcome")).Should().Be("changed");
        File.Exists(blank).Should().BeFalse("nothing is written until the changed tape is answered");
        drive.Tape.Should().BeSameAs(changed);

        JsonObject discard = new() { ["device"] = drive.Id, ["generation"] = drive.MountGeneration };
        args["discards"] = new JsonArray(discard);
        JsonObject discarded = Act(target, drive, "createBlank", args) ?? throw new AssertFailedException("No answer.");
        discarded.String("outcome").Should().Be("discarded");
        File.ReadAllBytes(blank).Should().BeEmpty();
        (drive.Media?.Label).Should().Be(blank);
        drive.Tape.Should().NotBeSameAs(changed);
        drive.Transport.Mode.Should().Be(TapeMode.Recording);
        MediaActions.Undoable(drive)?.Medium.Should().BeSameAs(changed);

        string taken = Path.Join(s_root, $"taken-{Guid.NewGuid():N}.tap");
        File.WriteAllBytes(taken, [9]);
        Action over = () => Act(target, drive, "createBlank", BlankTape(drive, taken));
        over.Should().Throw<IOException>().WithMessage("*already exists*");
        File.ReadAllBytes(taken).Should().Equal(9);
        (drive.Media?.Label).Should().Be(blank);
    }

    /// <summary>
    ///  A Datasette's blank tape goes in as a TAP to play, for its RECORD key to record onto in place; a WAV, which
    ///  holds pulses only to the nearest sample, is refused before anything is written.
    /// </summary>
    [TestMethod]
    public void ADatasettesBlankTapeGoesInForRecord()
    {
        CommodoreDatasette deck = new("cassette1", "Cassette #1", "Cassette port", 1_000_000);
        string wave = Path.Join(s_root, $"datasette-{Guid.NewGuid():N}.wav");
        Action refused = () => MediaActions.Device(deck, "createBlank", BlankTape(deck, wave), (_, _) => throw new AssertFailedException("Inserted."));
        refused.Should().Throw<ArgumentException>().WithMessage("*.tap*");
        File.Exists(wave).Should().BeFalse();

        string blank = Path.Join(s_root, $"datasette-{Guid.NewGuid():N}.tap");
        JsonObject created = MediaActions.Device(deck, "createBlank", BlankTape(deck, blank), (action, args) =>
        {
            action.Should().Be("insert");
            CommodoreTapeMedia.Insert(deck, args.String("path") ?? throw new AssertFailedException("The new image has no path."));
        }) ?? throw new AssertFailedException("The blank tape was not inserted.");

        created.String("outcome").Should().Be("inserted");
        (deck.Media?.Label).Should().Be(blank);
        (deck.Media?.Changed).Should().BeFalse();
        deck.Mode.Should().Be(TapeMode.Playing);
        MediaActions.Device(deck, "record", []).Should().BeNull("RECORD on an inserted Datasette tape remains an in-place machine action");
        deck.Record();
        deck.Mode.Should().Be(TapeMode.Recording);
    }

    /// <summary>
    ///  A recording-style blank cannot be created off-machine because its transient recording mode is not saved.
    /// </summary>
    [TestMethod]
    public void ARecordingBlankCannotBeCreatedOffMachine()
    {
        string path = Path.Join(s_root, $"off-machine-{Guid.NewGuid():N}.tap");
        JsonObject request = new()
        {
            ["configuration"] = new JsonObject { ["machine"] = "altair" },
            ["request"] = "device",
            ["arguments"] = new JsonObject
            {
                ["id"] = "cassette",
                ["action"] = "createBlank",
                ["blank"] = BlankMedium.TapeId,
                ["mountGeneration"] = 0,
                ["path"] = path
            }
        };

        Action create = () => OffMachine.Change(request);
        create.Should().Throw<InvalidOperationException>().WithMessage("*only be created while the machine runs*");
        File.Exists(path).Should().BeFalse();
    }

    /// <summary>
    ///  A Color Computer recording blank is written in either format its tape drive supports.
    /// </summary>
    [TestMethod]
    public void AColorComputerBlankRecordingCanBeCasOrWave()
    {
        foreach (string extension in new[] { "cas", "wav" })
        {
            CocoDebugTarget target = CocoDebugTarget.Launch([]);
            CocoCassetteDrive drive = target.Devices.Installed.OfType<CocoCassetteDrive>().Single();
            string path = Path.Join(s_root, $"blank-{Guid.NewGuid():N}.{extension}");
            JsonObject created = MediaActions.Device(
                drive,
                "createBlank",
                BlankTape(drive, path),
                (action, args) => target.DeviceAction(drive, action, args))
                ?? throw new AssertFailedException("The recording blank was not created.");

            created.String("outcome").Should().Be("inserted");
            File.Exists(path).Should().BeTrue();
            drive.Media?.Label.Should().Be(path);
            drive.Media?.Format.Should().Be(extension.ToUpperInvariant());
        }
    }

    private static JsonObject BlankTape(IDevice device, string path)
    {
        JsonObject args = [];
        args["path"] = path;
        args["blank"] = BlankMedium.TapeId;
        args["mountGeneration"] = ((IMediumSlot)device).MountGeneration;
        return args;
    }

    // A Model I with Level II from the SDK's sources, run to its READY prompt.
    private static Trs80DebugTarget Trs80()
    {
        Trs80DebugTarget target = Trs80DebugTarget.Launch(new JsonObject { ["expansionInterface"] = false });
        Run(target.Machine, seconds: 1);
        Type(target.Machine, "\r");
        Run(target.Machine, seconds: 3);
        return target;
    }

    private static AltairDebugTarget Altair() => AltairDebugTarget.Launch([]);

    // A Model 100 on a ROM of zeros, which the cassette needs nothing of.
    private static Trs80Model100DebugTarget Model100(string image)
    {
        string rom = Path.Join(s_root, $"rom-{Guid.NewGuid():N}.bin");
        File.WriteAllBytes(rom, new byte[32 * 1024]);
        JsonObject args = new() { ["rom"] = rom, ["ramImage"] = image, ["time"] = "2026-11-26T09:30:00" };
        return Trs80Model100DebugTarget.Launch(args);
    }

    // Sends bytes through the 88-ACR, a character time each.
    private static void Send(AltairDebugTarget target, string text)
    {
        AltairSio acr = target.Machine.Bus.Acr ?? throw new InvalidOperationException("The 88-ACR is missing.");
        foreach (char character in text)
        {
            acr.Write(1, (byte)character);
            target.Machine.Run((ulong)AltairTiming.CyclesPerCharacter(AltairBus.CassetteBaudRate) * 2);
        }
    }

    // Acts on a device as the debug session does: the host first, then the machine when the host leaves it to it.
    private static JsonObject? Act(IDebugTarget target, IDevice device, string action, JsonObject args)
    {
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => target.Devices.DeviceAction(device, what, with));
        if (answer is null) { target.Devices.DeviceAction(device, action, args); }
        return answer;
    }

    private static DriveImage Image(IDevice drive) =>
        MediaActions.ImageOf(drive)?.Invoke() ?? throw new InvalidOperationException("No image.");

    private static ITapeVolume TapeOf(DriveImage image) =>
        MediaRecognizer.Read(image.Bytes, image.Extension).SelectMany(reading => reading.Volumes).OfType<ITapeVolume>().First();

    private static JsonObject Rewrite(IDebugTarget target, IDevice drive, byte[] changed, DriveImage from, string label) =>
        MediaActions.Rewrite(drive, changed, from.Extension, from.Stamp, label,
            (what, with) => target.Devices.DeviceAction(drive, what, with));

    private static string? MediaSaved(IDebugTarget target, IDevice device) => Act(target, device, "save", [])?.String("outcome");

    private static void Run(Trs80Machine machine, double seconds) => machine.Run((ulong)(seconds * Trs80Timing.ClockHertz));

    private static void RunUntil(Trs80Machine machine, Func<bool> condition, double seconds)
    {
        // Recovery and recording checks inspect intermediate tape state, so they execute real cycles.
        MediaRun.Until(new Trs80DebugTarget(machine, revision: null), condition,
            (ulong)(seconds * Trs80Timing.ClockHertz), "TRS-80 tape transport", tape: MediaSpeed.Normal,
            checkInterval: Trs80Timing.ClockHertz / 100);
    }

    // Types each character, running until the keyboard has pressed and released it.
    private static void Type(Trs80Machine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Keyboard.Type((byte)character); }
        while (machine.Bus.Keyboard.IsTyping) { machine.Run(1000); }
    }

    private static string Screen(Trs80Machine machine)
    {
        char[] screen = new char[Trs80Video.Columns * Trs80Video.Rows];
        for (int index = 0; index < screen.Length; index++)
        {
            byte code = machine.Bus.Video.Read(index);
            screen[index] = code is >= 0x20 and < 0x80 ? (char)code : ' ';
        }

        return new(screen);
    }

    private static string Id() => $"test-{Guid.NewGuid():N}";

    private static RecoveryJournal Open(string id) => RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("The journal is taken.");

    // Ends a session as a process that stops without closing its journal does.
    private static void Crash(RecoveryJournal journal) => journal.Release();

    private static JsonObject? Offered(string id) =>
        RecoveryJournal.Unclean().OfType<JsonObject>().FirstOrDefault(journal => journal.String("id") == id);

    private static JsonArray Disks(string id) =>
        JsonNode.Parse(File.ReadAllText(Path.Join(RecoveryJournal.Root, id, "journal.json")))?["disks"]?.AsArray() ?? [];

    // The tape in a recorder, which a test needs there.
    private static T In<T>(T? tape) where T : class => tape ?? throw new InvalidOperationException("The recorder is empty.");

    // A request's path.
    private static JsonObject At(string path) => new() { ["path"] = path };

    // Asks to save a drive's medium to a path.
    private static JsonObject To(string path) => new() { ["path"] = path };
}
