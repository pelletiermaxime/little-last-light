package main

import (
	"context"
	"errors"
	"io"
	"os"
	"os/exec"
	"path/filepath"
)

const alphaRepo = "pelletiermaxime/little-last-light-alpha"

var errAlphaAccess = errors.New("Private updates unavailable. Check your connection and sign in with gh auth login on an account with alpha access.")

// Only the CLI handles GitHub sign-in. The launcher never reads a token.
var privateGitHub = func(ctx context.Context, args ...string) (io.ReadCloser, error) {
	cmd := exec.CommandContext(ctx, "gh", args...)
	hideConsole(cmd)
	cmd.Env = append(os.Environ(), "GH_PROMPT_DISABLED=1", "GH_NO_UPDATE_NOTIFIER=1")
	reader, writer := io.Pipe()
	cmd.Stdout = writer
	if err := cmd.Start(); err != nil {
		return nil, errors.New("For private updates, install GitHub CLI and run gh auth login. You can still play the installed game.")
	}
	go func() { writer.CloseWithError(cmd.Wait()) }()
	return reader, nil
}

// Stamped with the bundled game archive's digest, separate from online updates.
var seedHash string

func profileDir() (string, error) {
	profile, err := os.UserConfigDir()
	return filepath.Join(profile, "Godot", "app_userdata", appName()+" Launcher"), err
}

func seedGame(path string) error {
	if !alpha() || !validTag(launcherTag) || seedHash == "" || !filepath.IsAbs(path) {
		return errors.New("invalid bundled build")
	}
	dir, err := profileDir()
	if err != nil {
		return err
	}
	if err = os.MkdirAll(dir, 0700); err != nil {
		return err
	}
	if err = os.Chdir(dir); err != nil {
		return err
	}
	l, err := lock("update.lock")
	if err != nil {
		return err
	}
	defer l.Close()
	var s State
	if err = s.load(); err != nil {
		return err
	}
	if s.Current != nil && !newer(launcherTag, s.Current.Tag) {
		return nil
	}
	return s.replace(&Release{Tag: launcherTag, Hash: seedHash,
		Notes: "Welcome to the private alpha.\n- Your Free Edition progress is separate.\n- This build is ready for offline play."}, path)
}
