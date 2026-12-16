package main

import (
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
)

// Stamped by build.sh from the same project version as the release.
var launcherTag string

var alphaVersion = regexp.MustCompile(`^v1\.0\.0-alpha\.[1-9][0-9]{0,4}$`)

func alpha() bool { return strings.HasPrefix(launcherTag, "v1.0.0-alpha.") }

func appName() string {
	if alpha() {
		return "Little Last Light Alpha"
	}
	return "Little Last Light"
}

func setupName() string {
	if alpha() {
		return "little-last-light-alpha-setup-windows-x86_64.exe"
	}
	return setupAsset
}

func validTag(tag string) bool {
	if alpha() {
		return alphaVersion.MatchString(tag)
	}
	return version.MatchString(tag)
}

func needsSetup(r *Release, installed string) bool {
	return r.setup != nil && validTag(installed) && newer(r.Tag, installed)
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
	err = downloadAsset(setupName(), r, tmp, func(n int64) { e.Received = n; emit() })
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
	path, err := filepath.Abs(setupName())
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
	dir, err := profileDir()
	if err != nil {
		return err
	}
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
	os.Remove(setupName())
	os.Remove("installed.json")
	return nil
}
