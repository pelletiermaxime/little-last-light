package main

import (
	"bytes"
	"context"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

func TestPrivateAlpha(t *testing.T) {
	root := t.TempDir()
	t.Chdir(root)
	t.Setenv("APPDATA", root)
	t.Setenv("XDG_CONFIG_HOME", root)
	oldTag, oldHash, oldGitHub := launcherTag, seedHash, privateGitHub
	t.Cleanup(func() { launcherTag, seedHash, privateGitHub = oldTag, oldHash, oldGitHub })
	first, path := fixture(t, runtime.GOOS == "windows", "v1.0.0-alpha.9", "")
	launcherTag, seedHash = first.Tag, first.Hash
	if validTag("v0.3.2") || validTag("v1.0.0") || validTag("v1.0.0-alpha.01") {
		t.Fatal("accepted another channel or a malformed alpha")
	}
	if err := seedGame(path); err != nil {
		t.Fatal(err)
	}
	dir, _ := os.Getwd()
	if filepath.Base(dir) != "Little Last Light Alpha Launcher" {
		t.Fatal("wrong profile", dir)
	}
	next, nextPath := fixture(t, runtime.GOOS == "windows", "v1.0.0-alpha.10", "")
	data, err := os.ReadFile(nextPath)
	if err != nil {
		t.Fatal(err)
	}
	meta := fmt.Sprintf(`{"tag_name":%q,"published_at":"2026-12-16T00:00:00Z","assets":[{"name":%q,"state":"uploaded","size":%d,"digest":"sha256:%s"},{"name":%q,"state":"uploaded","size":1,"digest":"sha256:%s"}]}`, next.Tag, archive, len(data), next.Hash, setupName(), first.Hash)
	privateGitHub = func(_ context.Context, args ...string) (io.ReadCloser, error) {
		switch strings.Join(args, " ") {
		case "api --hostname github.com repos/" + alphaRepo + "/releases/latest":
			return io.NopCloser(strings.NewReader(meta)), nil
		case "release download " + next.Tag + " --repo github.com/" + alphaRepo + " --pattern " + archive + " --output -":
			return io.NopCloser(bytes.NewReader(data)), nil
		}
		t.Fatal(args)
		return nil, nil
	}
	var e Event
	if err := e.run("install", next.Tag, func() {}); err != nil {
		t.Fatal(err)
	}
	if !needsSetup(e.Latest, first.Tag) || e.Current.Tag != next.Tag || e.Previous.Tag != first.Tag || !e.Current.valid() {
		t.Fatal("alpha update failed")
	}
	if err := seedGame(path); err != nil {
		t.Fatal(err)
	}
	privateGitHub = func(context.Context, ...string) (io.ReadCloser, error) { return nil, errAlphaAccess }
	var offline Event
	if offline.run("check", "-", func() {}) != errAlphaAccess || offline.Current.Tag != next.Tag {
		t.Fatal("lost installed build offline or downgraded on reinstall")
	}
	if err := offline.rollback(); err != nil || offline.Current.Tag != first.Tag {
		t.Fatal("could not roll back", err)
	}
}
