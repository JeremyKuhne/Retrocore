// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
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
        JsonObject? recorded = Act(target, drive, "record", At(cas));
        recorded.Should().NotBeNull("the host acted on the empty recorder");
        recorded?.Count.Should().Be(0);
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
        List<JournalDisk> waiting = MediaActions.Journal(target.Devices, journal, idle: true);
        waiting.Single().Waiting.Should().BeTrue();
        journal.Commit(MediaActions.Journal(target.Devices, journal, whole: true), close: true);
        Guid medium = MediaActions.Source(tape)?.Id ?? throw new InvalidOperationException("The tape has no source.");
        (journal.KeptOf(medium)?.MidWrite).Should().BeTrue();

        // The machine carries on and finishes the recording, which begins with what was kept.
        RunUntil(target.Machine, () => !target.Machine.Bus.Cassette.MotorOn, seconds: 30);
        tape.Bytes.Count.Should().BeGreaterThan(caught.Length);
        tape.Bytes.Take(caught.Length).Should().Equal(caught);

        // The next launch puts the tape back, as far as it got, changed against the blank file.
        Trs80DebugTarget next = Trs80();
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices, again).Should().BeEmpty();
        Trs80CassetteDrive back = next.Machine.Cassette;
        (back.Media?.Changed).Should().BeTrue();
        (back.Media?.Label).Should().Be(cas);
        back.Transport.Mode.Should().Be(TapeMode.Playing, "a recovered tape is there for CLOAD");
        CassetteImage recovered = next.Machine.Cassette.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        recovered.Bytes.Should().Equal(caught);

        (Act(next, back, "save", Speaking())?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(cas).Should().Equal(caught);
        (back.Media?.Changed).Should().BeFalse();
        again.Commit(MediaActions.Journal(next.Devices, again), close: true);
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
        journal.Commit(MediaActions.Journal(target.Devices, journal, idle: true));
        Crash(journal);
        JsonObject offered = Offered(id) ?? throw new InvalidOperationException("A session that did not stop cleanly is offered.");
        (offered["tapes"]?.GetValue<int>()).Should().Be(1, "its notices call the recording a tape");

        Trs80DebugTarget next = Trs80();
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices, again).Should().BeEmpty();
        (next.Machine.Cassette.Media?.Changed).Should().BeTrue();
        Type(next.Machine, "CLOAD \"B\"\r");
        RunUntil(next.Machine, () => next.Machine.Bus.Cassette.MotorOn, seconds: 5);
        RunUntil(next.Machine, () => !next.Machine.Bus.Cassette.MotorOn, seconds: 30);
        Type(next.Machine, "CLS\r");
        Run(next.Machine, seconds: 0.5);
        Type(next.Machine, "RUN\r");
        Run(next.Machine, seconds: 1);
        Screen(next.Machine).Should().Contain("BACK 42");
        again.Commit(MediaActions.Journal(next.Devices, again), close: true);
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
        JsonObject? refused = Act(target, drive, "save", Speaking());
        (refused?.String("outcome")).Should().Be("readOnly");
        (refused?.String("reason")).Should().Be("file");
        File.SetAttributes(cas, FileAttributes.Normal);
        File.ReadAllBytes(cas).Should().BeEmpty();
        (drive.Media?.Changed).Should().BeTrue();

        // The folder goes; saving there again, as agreed, cannot write the file.
        Directory.Delete(folder, recursive: true);
        (Act(target, drive, "save", Speaking())?.String("outcome")).Should().Be("conflict", "the blank file is gone");
        JsonObject again = Speaking();
        again["overwrite"] = new JsonObject { ["sha256"] = null };
        Action save = () => Act(target, drive, "save", again);
        save.Should().Throw<IOException>();
        (drive.Media?.Changed).Should().BeTrue("a failed save leaves the recording changed");
        tape.ToArray().Should().Equal(recorded);

        RecoveryJournal journal = Open(id);
        journal.Commit(MediaActions.Journal(target.Devices, journal));
        Disks(id).Should().ContainSingle("the journal keeps the recording");
        (Act(target, drive, "eject", Speaking())?.String("outcome")).Should().Be("changed");
        drive.Media.Should().NotBeNull("an eject asks first");

        Directory.CreateDirectory(folder);
        (Act(target, drive, "save", again)?.String("outcome")).Should().Be("saved");
        File.ReadAllBytes(cas).Should().Equal(recorded);
        journal.Commit(MediaActions.Journal(target.Devices, journal), close: true);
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
        JsonObject conflict = Act(target, drive, "save", Speaking()) ?? throw new InvalidOperationException("No answer.");
        conflict.String("outcome").Should().Be("conflict");
        File.ReadAllBytes(cas).Should().Equal(1, 2, 3);

        File.Delete(cas);
        File.WriteAllBytes(cas, [4, 5]);
        conflict = Act(target, drive, "save", Speaking()) ?? throw new InvalidOperationException("No answer.");
        conflict.String("outcome").Should().Be("conflict");
        string current = conflict["current"]?["sha256"]?.GetValue<string>() ?? throw new InvalidOperationException("No revision.");

        JsonObject overwrite = Speaking();
        overwrite["overwrite"] = new JsonObject { ["sha256"] = current };
        (Act(target, drive, "save", overwrite)?.String("outcome")).Should().Be("saved");
        byte[] saved = File.ReadAllBytes(cas);
        saved.Length.Should().BeGreaterThan(16, "the half second of leader recorded so far is saved");
        In(target.Machine.Cassette.Tape).Bytes.Should().BeEmpty("saving does not stop the recorder");
    }

    /// <summary>
    ///  Starting a recording never silently replaces a destination or drops the mounted tape: a conflict and a failed
    ///  path leave it in place, and only the current revision plus discard can replace it.
    /// </summary>
    [TestMethod]
    public void RecordingDestinationRequiresExactOverwriteBeforeReplacement()
    {
        string old = Path.Join(s_root, $"old-{Guid.NewGuid():N}.tap");
        string next = Path.Join(s_root, $"next-{Guid.NewGuid():N}.tap");
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        Act(target, drive, "record", At(old));
        Send(target, "OLD");
        AltairTape tape = In(drive.Tape);
        File.WriteAllText(next, "first");

        JsonObject args = To(next);
        JsonObject conflict = Act(target, drive, "record", args) ?? throw new InvalidOperationException("No answer.");
        conflict.String("outcome").Should().Be("conflict");
        conflict.String("device").Should().Be(drive.Id);
        conflict.Int("generation").Should().Be(drive.MountGeneration);
        conflict["baseline"].Should().BeNull();
        File.ReadAllText(next).Should().Be("first");
        drive.Tape.Should().BeSameAs(tape);
        MediaActions.Undoable(drive).Should().BeNull();

        string chosen = conflict.Object("current")?.String("sha256") ?? "";
        File.WriteAllText(next, "second");
        args["overwrite"] = new JsonObject { ["sha256"] = chosen };
        conflict = Act(target, drive, "record", args) ?? throw new InvalidOperationException("No answer.");
        conflict.String("outcome").Should().Be("conflict");
        File.ReadAllText(next).Should().Be("second");
        drive.Tape.Should().BeSameAs(tape);

        string missing = Path.Join(s_root, $"missing-{Guid.NewGuid():N}", "new.tap");
        FluentActions.Invoking(() => Act(target, drive, "record", To(missing)))
            .Should().Throw<ArgumentException>().WithMessage("*folder*does not exist*");

        drive.Tape.Should().BeSameAs(tape);

        args["overwrite"] = new JsonObject { ["sha256"] = conflict.Object("current")?.String("sha256") };
        args["discard"] = true;
        JsonObject replaced = Act(target, drive, "record", args) ?? throw new InvalidOperationException("No answer.");
        replaced.String("outcome").Should().Be("discarded");
        drive.Tape.Should().NotBeSameAs(tape);
        File.ReadAllBytes(next).Should().BeEmpty();
        File.ReadAllText(LocalData.BackupFor(next)).Should().Be("second");
        MediaActions.Undoable(drive)?.Medium.Should().BeSameAs(tape);
    }

    /// <summary>
    ///  A destination that changes after preflight is a structured answer for an empty or clean recorder, without
    ///  changing its mounted tape or its existing Undo.
    /// </summary>
    /// <param name="mounted">Whether a clean tape is mounted.</param>
    /// <param name="outcome">The late destination failure.</param>
    [TestMethod]
    [DataRow(false, "conflict")]
    [DataRow(true, "conflict")]
    [DataRow(false, "readOnly")]
    [DataRow(true, "readOnly")]
    public void TapeDestinationRacesAreAnswersForEmptyAndCleanDecks(bool mounted, string outcome)
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string old = Path.Join(s_root, $"undo-{Guid.NewGuid():N}.tap");
        Act(target, drive, "record", At(old));
        Send(target, "OLD");
        JsonObject discard = Speaking();
        discard["discard"] = true;
        Act(target, drive, "eject", discard);
        string undo = MediaActions.Undoable(drive)?.Id ?? throw new InvalidOperationException("No Undo.");

        AltairTape? tape = null;
        if (mounted)
        {
            tape = new();
            drive.Play(tape, "clean");
        }

        string path = Path.Join(s_root, $"race-{Guid.NewGuid():N}.tap");
        int calls = 0;
        JsonObject? answer = MediaActions.Device(drive, "record", To(path), (_, _) =>
        {
            calls++;
            File.WriteAllText(path, "outside");
            JsonObject args = To(path);
            if (outcome == "readOnly")
            {
                File.SetAttributes(path, FileAttributes.ReadOnly);
                args["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 };
            }

            try
            {
                target.DeviceAction(drive, "record", args);
            }
            finally
            {
                File.SetAttributes(path, FileAttributes.Normal);
            }
        });

        calls.Should().Be(1);
        answer?.String("outcome").Should().Be(outcome);
        answer?.String("action").Should().Be("record");
        answer?.String("path").Should().Be(path);
        drive.Tape.Should().BeSameAs(tape);
        MediaActions.Undoable(drive)?.Id.Should().Be(undo);
        File.SetAttributes(path, FileAttributes.Normal);
    }

    /// <summary>
    ///  An explicitly absent recording path stays absent after preflight; a file that appears before the machine
    ///  writes is a conflict, not a revision the client authorized.
    /// </summary>
    [TestMethod]
    public void AnExplicitlyAbsentRecordingPathRefusesAFileThatAppearsAfterPreflight()
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string path = Path.Join(s_root, $"absent-race-{Guid.NewGuid():N}.tap");
        JsonObject args = To(path);
        args["overwrite"] = new JsonObject { ["sha256"] = null };
        JsonObject? answer = MediaActions.Device(drive, "record", args, (_, request) =>
        {
            File.WriteAllText(path, "outside");
            target.DeviceAction(drive, "record", request);
        });

        answer?.String("outcome").Should().Be("conflict");
        answer?.String("action").Should().Be("record");
        answer?.Object("current")?.String("sha256").Should().Be(FileRevision.Read(path)?.Sha256);
        File.ReadAllText(path).Should().Be("outside");
        drive.Tape.Should().BeNull();
    }

    /// <summary>
    ///  A new-only recording rejects an occupied destination before asking about the changed tape, even when the
    ///  request names that file's revision or asks to make it writable.
    /// </summary>
    /// <param name="supports">Whether the client speaks the media answers.</param>
    /// <param name="readOnly">Whether the occupied destination is read-only.</param>
    [TestMethod]
    [DataRow(true, false)]
    [DataRow(false, true)]
    public void ANewRecordingRejectsAnOccupiedDestinationBeforeAskingAboutTheTape(bool supports, bool readOnly)
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string old = Path.Join(s_root, $"new-old-{Guid.NewGuid():N}.tap");
        Act(target, drive, "record", At(old));
        Send(target, "OLD");
        AltairTape tape = In(drive.Tape);
        string path = Path.Join(s_root, $"new-occupied-{Guid.NewGuid():N}.tap");
        File.WriteAllText(path, "outside");
        if (readOnly) { File.SetAttributes(path, FileAttributes.ReadOnly); }
        JsonObject args = supports ? To(path) : At(path);
        args["new"] = true;
        args["overwrite"] = new JsonObject { ["sha256"] = FileRevision.Read(path)?.Sha256 };
        args["makeWritable"] = true;
        bool called = false;
        try
        {
            FluentActions.Invoking(() => MediaActions.Device(drive, "record", args, (_, request) =>
            {
                called = true;
                target.DeviceAction(drive, "record", request);
            })).Should().Throw<IOException>().WithMessage("*already exists*blank image was not written*");

            called.Should().BeFalse("the occupied destination is refused in preflight");
            drive.Tape.Should().BeSameAs(tape);
            MediaActions.Undoable(drive).Should().BeNull();
            File.ReadAllText(path).Should().Be("outside");

            if (supports)
            {
                string absent = Path.Join(s_root, $"new-absent-{Guid.NewGuid():N}.tap");
                JsonObject waiting = To(absent);
                waiting["new"] = true;
                MediaActions.Device(drive, "record", waiting)?.String("outcome").Should().Be("changed");
                File.Exists(absent).Should().BeFalse("an absent destination still asks about the mounted tape");
                drive.Tape.Should().BeSameAs(tape);
            }
        }
        finally
        {
            if (readOnly) { File.SetAttributes(path, FileAttributes.Normal); }
        }
    }

    /// <summary>
    ///  The legacy media request still returns the machine's media state after an empty recorder was handled by the host.
    /// </summary>
    [TestMethod]
    public void LegacyMediaReturnsItsStateAfterAnEmptyRecord()
    {
        string path = Path.Join(s_root, $"legacy-{Guid.NewGuid():N}.tap");
        AltairDebugTarget target = Altair();
        JsonObject answer = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "cassette",
            ["action"] = "record",
            ["path"] = path,
        });

        answer.Object("cassette")?.String("path").Should().Be(path);
        File.ReadAllBytes(path).Should().BeEmpty();
    }

    /// <summary>
    ///  BBC and Atari record-to-file use the same destination guard, while their deck keys and the PET's RECORD still
    ///  act on the tape in place and do not touch a path.
    /// </summary>
    [TestMethod]
    public void DeckKeysStayInPlaceWhileFileRecordingsAreGuarded()
    {
        string bbcPath = Path.Join(s_root, $"bbc-{Guid.NewGuid():N}.uef");
        BbcMachine bbc = new(new BbcRoms(new byte[BbcRoms.RomSize], new byte[BbcRoms.CharacterRomSize]));
        BbcDebugTarget bbcTarget = new(bbc);
        bbc.Cassette.Insert(new AcornTape(), "old", "UEF");
        AcornTape bbcTape = In(bbc.Cassette.Tape);
        File.WriteAllText(bbcPath, "old");
        JsonObject bbcConflict = Act(bbcTarget, bbc.Cassette, "record", To(bbcPath)) ?? throw new InvalidOperationException("No answer.");
        bbcConflict.String("outcome").Should().Be("conflict");
        bbc.Cassette.Tape.Should().BeSameAs(bbcTape);
        Act(bbcTarget, bbc.Cassette, "record", Speaking()).Should().BeNull();
        bbc.Cassette.Tape.Should().BeSameAs(bbcTape);
        bbc.Cassette.Mode.Should().Be(TapeMode.Recording);

        string atariPath = Path.Join(s_root, $"atari-{Guid.NewGuid():N}.cas");
        AtariMachine atari = new(new AtariRoms(new byte[AtariRoms.Size]));
        AtariDebugTarget atariTarget = new(atari);
        atari.Cassette.Insert(new AtariTape(), "old");
        AtariTape atariTape = In(atari.Cassette.Tape);
        File.WriteAllText(atariPath, "old");
        JsonObject atariConflict = Act(atariTarget, atari.Cassette, "record", To(atariPath)) ?? throw new InvalidOperationException("No answer.");
        atariConflict.String("outcome").Should().Be("conflict");
        atari.Cassette.Tape.Should().BeSameAs(atariTape);
        Act(atariTarget, atari.Cassette, "record", Speaking()).Should().BeNull();
        atari.Cassette.Tape.Should().BeSameAs(atariTape);
        atari.Cassette.Mode.Should().Be(TapeMode.Recording);

        string petPath = Path.Join(s_root, $"pet-{Guid.NewGuid():N}.tap");
        File.WriteAllText(petPath, "untouched");
        CommodoreDatasette pet = new("cassette1", "Cassette #1", "port", 1_000_000);
        CommodoreTape petTape = new();
        pet.Insert(petTape, "old", "TAP");
        MediaActions.Device(pet, "record", To(petPath), (_, _) => pet.Record()).Should().BeNull();
        pet.Record();
        pet.Tape.Should().BeSameAs(petTape);
        pet.Mode.Should().Be(TapeMode.Recording);
        File.ReadAllText(petPath).Should().Be("untouched");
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
        journal.Commit(MediaActions.Journal(target.Devices, journal, whole: true), close: true);
        AltairDebugTarget next = Altair();
        AltairCassette back = next.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices, again).Should().BeEmpty();
        (back.Media?.Changed).Should().BeTrue();
        back.Transport.Mode.Should().Be(TapeMode.Playing);
        In(back.Tape).ToArray().Should().Equal("HI"u8.ToArray());

        // A file written at its path meanwhile is a conflict; a read-only file is refused.
        File.WriteAllBytes(tap, [9]);
        (Act(next, back, "save", Speaking())?.String("outcome")).Should().Be("conflict");
        File.WriteAllBytes(tap, []);
        File.SetAttributes(tap, FileAttributes.ReadOnly);
        (Act(next, back, "save", Speaking())?.String("outcome")).Should().Be("readOnly");
        File.SetAttributes(tap, FileAttributes.Normal);
        (back.Media?.Changed).Should().BeTrue();

        // Crashed: a checkpoint keeps it, and the launch after puts it back once more.
        again.Commit(MediaActions.Journal(next.Devices, again));
        Crash(again);
        AltairDebugTarget last = Altair();
        RecoveryJournal third = Open(id);
        MediaActions.Recover(last.Devices, third).Should().BeEmpty();
        AltairCassette kept = last.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        In(kept.Tape).ToArray().Should().Equal("HI"u8.ToArray());
        MediaSaved(last, kept).Should().Be("saved");
        File.ReadAllBytes(tap).Should().Equal("HI"u8.ToArray());
        third.Commit(MediaActions.Journal(last.Devices, third), close: true);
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
        journal.Commit(MediaActions.Journal(target.Devices, journal, whole: true), close: true);
        Apple1DebugTarget next = Apple1DebugTarget.Launch([]);
        Apple1CassetteDrive back = next.Machine.CassetteDrive ?? throw new InvalidOperationException("No cassette interface.");
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices, again).Should().BeEmpty();
        In(back.Tape).HalfCycles.Should().Equal(tape.HalfCycles, "the journal keeps the half cycles themselves");

        JsonObject saved = Act(next, back, "save", Speaking()) ?? throw new InvalidOperationException("No answer.");
        saved.String("outcome").Should().Be("saved");
        (saved["notes"]?.AsArray()).Should().ContainSingle();
        saved["losses"].Should().BeNull();
        (back.Media?.Changed).Should().BeFalse("a WAV file is read back the same");
        Apple1Tape.FromWave(File.ReadAllBytes(wav)).HalfCycles.Count.Should().BeInRange(tape.HalfCycles.Count - 2, tape.HalfCycles.Count + 1);
        again.Commit(MediaActions.Journal(next.Devices, again), close: true);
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
        journal.Commit(MediaActions.Journal(target.Devices, journal, whole: true), close: true);
        Trs80Model100DebugTarget next = Model100(Path.Join(folder, "m100.ram"));
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices, again).Should().BeEmpty();
        Trs80Model100Tape back = next.Machine.Bus.CassetteDrive.Tape ?? throw new InvalidOperationException("The recorder is empty.");
        back.StartsHigh.Should().Be(tape.StartsHigh);
        back.HalfCycles.Should().Equal(tape.HalfCycles);
        (Act(next, next.Machine.Bus.CassetteDrive, "save", Speaking())?.String("outcome")).Should().Be("saved");
        Trs80Model100Tape.FromWave(File.ReadAllBytes(wav)).HalfCycles.Should().NotBeEmpty();
        again.Commit(MediaActions.Journal(next.Devices, again), close: true);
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

        (Act(target, drive, "save", Speaking())?.String("outcome")).Should().Be("saved");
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
        journal.Commit(MediaActions.Journal(target.Devices, journal, whole: true), close: true);
        Trs80Model100DebugTarget next = Model100(Path.Join(folder, "m100.ram"));
        RecoveryJournal again = Open(id);
        MediaActions.Recover(next.Devices, again).Should().BeEmpty();
        Trs80Model100CassetteDrive back = next.Machine.Bus.CassetteDrive;
        (back.Media?.Format).Should().Be("BA");
        (back.Media?.Changed).Should().BeTrue("a lossy save leaves the recording changed");
        (Act(next, back, "save", Speaking())?.String("outcome")).Should().Be("losses", "the .BA file's codec came back");
        again.Commit(MediaActions.Journal(next.Devices, again), close: true);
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
    ///  A blank recording refuses a file another writer puts at its path after creation's preflight, even when the
    ///  request carries overwrite authorization.
    /// </summary>
    [TestMethod]
    public void ABlankRecordingRefusesAFileThatAppearsAfterPreflight()
    {
        AltairDebugTarget target = Altair();
        AltairCassette drive = target.Machine.Bus.Cassette ?? throw new InvalidOperationException("The 88-ACR is missing.");
        string path = Path.Join(s_root, $"blank-race-{Guid.NewGuid():N}.tap");
        JsonObject args = BlankTape(drive, path);
        args["overwrite"] = new JsonObject { ["sha256"] = "outside" };

        FluentActions.Invoking(() => MediaActions.Device(drive, "createBlank", args, (action, request) =>
        {
            action.Should().Be("record");
            request.Bool("new").Should().BeTrue();
            File.WriteAllText(path, "outside");
            target.DeviceAction(drive, action, request);
        })).Should().Throw<IOException>().WithMessage("*already exists*");

        File.ReadAllText(path).Should().Be("outside");
        drive.Tape.Should().BeNull();
        MediaActions.Undoable(drive).Should().BeNull();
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
            CocoCassetteDrive drive = target.Devices.OfType<CocoCassetteDrive>().Single();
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
        JsonObject args = Speaking();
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
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => target.DeviceAction(device, what, with));
        if (answer is null) { target.DeviceAction(device, action, args); }
        return answer;
    }

    private static string? MediaSaved(IDebugTarget target, IDevice device) => Act(target, device, "save", Speaking())?.String("outcome");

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

    // Arguments from a client that speaks media's answers.
    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = 1 };

    // Asks to save a drive's medium to a path, as a client that speaks retro/media does.
    private static JsonObject To(string path) => new() { ["supportsRetrocoreMedia"] = 1, ["path"] = path };
}
