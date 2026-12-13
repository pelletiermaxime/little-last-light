package main

import (
	"errors"
	"os"
	"os/exec"
	"path/filepath"
)

// Stamped by build.sh from the same project version as the release.
var launcherTag string

func needsSetup(r *Release, installed string) bool {
	return r.setup != nil && version.MatchString(installed) && newer(r.Tag, installed)
}

func (e *Event) updateLauncher(r *Release, emit func()) error {
	e.Phase = "Updating launcher " + r.Tag
	e.SetupSize = r.Size
	emit()
	tmp, err := os.CreateTemp(".", "setup-")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	err = downloadAsset(setupAsset, r, tmp, func(n int64) { e.Received = n; emit() })
	closeErr := tmp.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	hash, err := digest(tmp.Name())
	if err != nil || hash != r.Hash {
		return errors.New("Launcher checksum mismatch. The download was discarded.")
	}
	path, err := filepath.Abs(setupAsset)
	if err != nil || os.Rename(tmp.Name(), path) != nil {
		return errors.New("Cannot save launcher update.")
	}
	cmd := exec.Command(path, "/S", "/UPDATE")
	if err := cmd.Start(); err != nil {
		os.Remove(path)
		return errors.New("Cannot start launcher update. Run Windows Setup again.")
	}
	e.Restart = true
	return cmd.Process.Release()
}

// The launcher and game use separate Godot profiles. Only remove known
// files from the two build folders recorded by this launcher.
func removeBuilds() error {
	profile, err := os.UserConfigDir()
	if err != nil {
		return err
	}
	dir := filepath.Join(profile, "Godot", "app_userdata", "Little Last Light Launcher")
	if err := os.Chdir(dir); err != nil {
		if os.IsNotExist(err) {
			return nil
		}
		return err
	}
	l, err := lock("update.lock")
	if err != nil {
		return err
	}
	defer l.Close()
	var state State
	if err := state.load(); err != nil {
		return err
	}
	for _, b := range []*Build{state.Current, state.Previous} {
		if b == nil {
			continue
		}
		info, err := os.Lstat(b.Folder)
		if err != nil || !info.IsDir() {
			continue
		}
		for _, name := range []string{binary, "version.txt", "LICENSE.txt", "THIRD_PARTY_NOTICES.txt", "README.md", "little-last-light-source.zip"} {
			if err := os.Remove(filepath.Join(b.Folder, name)); err != nil && !os.IsNotExist(err) {
				return err
			}
		}
		os.Remove(b.Folder) // Leave any extra user files alone.
	}
	os.Remove(setupAsset)
	os.Remove("installed.json")
	return nil
}
