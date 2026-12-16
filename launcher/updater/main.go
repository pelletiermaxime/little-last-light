// Each invocation owns a single update operation. The launcher polls a
// per-request snapshot. Only a verified, complete installation can be active.
package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
)

type Build struct {
	Release
	Folder, FileHash string
}
type State struct {
	Current, Previous *Build
}
type Event struct {
	State
	Restart           bool
	SetupSize         int64
	Latest            *Release
	Phase, Error, Exe string
	Received          int64
}

func writeJSON(path string, v any) error {
	data, err := json.Marshal(v)
	if err != nil {
		return err
	}
	tmp, err := os.CreateTemp(filepath.Dir(path), ".write-")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	_, err = tmp.Write(data)
	if err == nil {
		err = tmp.Sync()
	}
	closeErr := tmp.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	return os.Rename(tmp.Name(), path)
}

var folder = regexp.MustCompile("^build-[0-9]+$")

func (b *Build) valid() bool {
	if b == nil || !folder.MatchString(b.Folder) || !validTag(b.Tag) {
		return false
	}
	path := filepath.Join(b.Folder, binary)
	info, err := os.Lstat(path)
	if err != nil || !info.Mode().IsRegular() || (runtime.GOOS == "linux" && info.Mode()&0100 == 0) {
		return false
	}
	hash, err := digest(path)
	return err == nil && hash == b.FileHash
}

func (s *State) load() error {
	raw, err := os.ReadFile("installed.json")
	if errors.Is(err, os.ErrNotExist) {
		return nil
	}
	if err != nil || json.Unmarshal(raw, s) != nil {
		return errors.New("Could not read the install record. Your saves are separate.")
	}
	if !s.Previous.valid() {
		s.Previous = nil
	}
	if !s.Current.valid() {
		s.Current, s.Previous = s.Previous, nil
	}
	return nil
}

func (s *State) commit(next State) error {
	if err := writeJSON("installed.json", next); err != nil {
		return errors.New("Could not save the new installation. Check free disk space.")
	}
	*s = next
	return nil
}

func (s *State) rollback() error {
	if !s.Previous.valid() {
		return errors.New("The previous build is unavailable.")
	}
	return s.commit(State{Current: s.Previous, Previous: s.Current})
}

func (s *State) install(r *Release, path string) error {
	hash, err := digest(path)
	if err != nil || hash != r.Hash {
		return errors.New("Checksum mismatch. The download was discarded.")
	}
	if s.Previous != nil && s.Previous.Hash == hash && s.Previous.Tag == r.Tag && s.Previous.valid() {
		return s.commit(State{Current: s.Previous, Previous: s.Current})
	}
	dir, err := os.MkdirTemp(".", "build-")
	if err != nil {
		return err
	}
	dir = filepath.Base(dir)
	defer func() {
		if s.Current == nil || s.Current.Folder != dir {
			os.RemoveAll(dir)
		}
	}()
	if err = unpack(path, dir, r.Tag, runtime.GOOS == "windows"); err != nil {
		return errors.New("Could not unpack a matching game build. Check free disk space and retry.")
	}
	fileHash, err := digest(filepath.Join(dir, binary))
	if err != nil {
		return err
	}
	return s.commit(State{Current: &Build{*r, dir, fileHash}, Previous: s.Current})
}

func (e *Event) run(action, expected string, emit func()) error {
	l, err := lock("update.lock")
	if err != nil {
		return errors.New("Another launcher is busy or the install folder is unavailable.")
	}
	defer l.Close()
	if err = e.load(); err != nil {
		e.State = State{}
		return err
	}
	if action == "rollback" {
		if e.Previous == nil || e.Previous.Tag != expected {
			return errors.New("Previous version changed. Refresh and try again.")
		}
		return e.rollback()
	}
	if action != "check" && action != "install" {
		return errors.New("Unknown action.")
	}
	e.Phase = "Checking for updates"
	emit()
	e.Latest, err = latest()
	if err != nil {
		return err
	}
	r := e.Latest
	if action == "check" {
		if managedInstall() {
			// A previous installer may still be exiting. Retry cleanup on the next check.
			os.Remove(setupName())
			if expected == "auto" && needsSetup(r, launcherTag) {
				return e.updateLauncher(r.setup, emit)
			}
		}
		return nil
	}
	if expected != r.Tag {
		return errors.New("A newer release appeared. Check for updates again.")
	}
	if e.Current != nil && !newer(r.Tag, e.Current.Tag) {
		return nil
	}
	tmp, err := os.CreateTemp(".", "download-")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	e.Phase = "Downloading " + r.Tag
	emit()
	err = download(r, tmp, func(n int64) { e.Received = n; emit() })
	closeErr := tmp.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	e.Phase = "Verifying and installing"
	e.Received = r.Size
	emit()
	return e.replace(r, tmp.Name())
}

func (s *State) replace(r *Release, path string) error {
	old := s.Previous
	if err := s.install(r, path); err != nil {
		return err
	}
	if old != nil && old.Folder != s.Current.Folder && (s.Previous == nil || old.Folder != s.Previous.Folder) {
		os.RemoveAll(old.Folder)
	}
	return nil
}

func main() {
	if len(os.Args) == 3 && os.Args[1] == "--seed" {
		if seedGame(os.Args[2]) != nil {
			os.Exit(1)
		}
		return
	}
	if len(os.Args) == 2 && os.Args[1] == "--remove-builds" && managedInstall() {
		if err := removeBuilds(); err != nil {
			os.Exit(1)
		}
		return
	}
	if len(os.Args) != 5 || !regexp.MustCompile("^[0-9]+$").MatchString(os.Args[2]) {
		os.Exit(2)
	}
	if os.Chdir(os.Args[1]) != nil {
		os.Exit(2)
	}
	out := "job-" + os.Args[2] + ".json"
	e := Event{Exe: binary}
	emit := func() {
		if err := writeJSON(out, e); err != nil {
			fmt.Fprintln(os.Stderr, "Cannot write progress")
		}
	}
	if err := e.run(os.Args[3], strings.TrimSpace(os.Args[4]), emit); err != nil {
		e.Error = err.Error()
	}
	e.Phase = "done"
	emit()
}
