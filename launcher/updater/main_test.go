package main

import (
	"archive/tar"
	"archive/zip"
	"compress/gzip"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

func fixture(t *testing.T, windows bool, tag, extra string) (*Release, string) {
	t.Helper()
	_, exe := platform(windows)
	files := map[string]string{"version.txt": tag[1:] + "\n", exe: "example game " + tag}
	if extra != "" {
		files[extra] = "unexpected"
	}
	f, err := os.CreateTemp(t.TempDir(), "test")
	if err != nil {
		t.Fatal(err)
	}
	if windows {
		w := zip.NewWriter(f)
		for name, data := range files {
			entry, err := w.Create(name)
			if err != nil {
				t.Fatal(err)
			}
			if _, err = entry.Write([]byte(data)); err != nil {
				t.Fatal(err)
			}
		}
		if err = w.Close(); err != nil {
			t.Fatal(err)
		}
	} else {
		g := gzip.NewWriter(f)
		w := tar.NewWriter(g)
		for name, data := range files {
			if err = w.WriteHeader(&tar.Header{Name: "./" + name, Typeflag: tar.TypeReg, Size: int64(len(data))}); err != nil {
				t.Fatal(err)
			}
			if _, err = w.Write([]byte(data)); err != nil {
				t.Fatal(err)
			}
		}
		if err = w.Close(); err != nil {
			t.Fatal(err)
		}
		if err = g.Close(); err != nil {
			t.Fatal(err)
		}
	}
	f.Close()
	hash, err := digest(f.Name())
	if err != nil {
		t.Fatal(err)
	}
	return &Release{Tag: tag, Hash: hash}, f.Name()
}

func TestPlatforms(t *testing.T) {
	for _, windows := range []bool{false, true} {
		r, path := fixture(t, windows, "v0.1.4", "")
		if err := unpack(path, t.TempDir(), r.Tag, windows); err != nil {
			t.Fatal(err)
		}
		if unpack(path, t.TempDir(), "v0.1.5", windows) == nil {
			t.Fatal("accepted mismatched version")
		}
		for _, name := range []string{"../outside", "folder/extra", "C:\\foreign", "override.cfg"} {
			r, path = fixture(t, windows, "v0.1.4", name)
			if unpack(path, t.TempDir(), r.Tag, windows) == nil {
				t.Fatal("accepted", name)
			}
		}
	}
}

func TestUpdateRollbackAndOffline(t *testing.T) {
	t.Chdir(t.TempDir())
	var state State
	first, path := fixture(t, runtime.GOOS == "windows", "v0.1.3", "")
	if err := state.install(first, path); err != nil {
		t.Fatal(err)
	}
	next, nextPath := fixture(t, runtime.GOOS == "windows", "v0.1.4", "")
	if state.install(next, path) == nil {
		t.Fatal("accepted wrong checksum")
	}
	if !state.Current.valid() || state.Current.Tag != first.Tag {
		t.Fatal("lost last good build")
	}
	if err := state.install(next, nextPath); err != nil {
		t.Fatal(err)
	}
	if err := state.rollback(); err != nil {
		t.Fatal(err)
	}
	mockGitHub(t, func(*http.Request) (*http.Response, error) {
		return nil, fmt.Errorf("offline")
	})
	var event Event
	if event.run("check", "-", func() {}) == nil || event.Current.Tag != first.Tag || !event.Current.valid() {
		t.Fatal("offline play failed")
	}
	if event.Previous.Tag != next.Tag {
		t.Fatal("rollback lost newer build")
	}
	if err := os.WriteFile(filepath.Join(event.Current.Folder, binary), []byte("broken"), 0600); err != nil {
		t.Fatal(err)
	}
	var recovered State
	if err := recovered.load(); err != nil || !recovered.Current.valid() || recovered.Current.Tag != next.Tag {
		t.Fatal("did not recover")
	}
}

func TestLock(t *testing.T) {
	path := filepath.Join(t.TempDir(), "lock")
	one, err := lock(path)
	if err != nil {
		t.Fatal(err)
	}
	defer one.Close()
	if two, err := lock(path); err == nil {
		two.Close()
		t.Fatal("concurrent writer")
	}
}

func TestRelease(t *testing.T) {
	if !newer("v0.1.10", "v0.1.9") || newer("v0.1.9", "v0.2.0") || newer("v1.0.0", "v1.0.0") {
		t.Fatal("ordering")
	}
	raw := fmt.Sprintf(`{"tag_name":"v0.1.4","published_at":"2026-12-12T00:00:00Z","body":"## Changes\n- One\n## Downloads\nTwo","assets":[{"name":%q,"state":"uploaded","size":77,"digest":"sha256:%s"}]}`, archive, strings.Repeat("a", 64))
	r, err := parseRelease([]byte(raw))
	if err != nil || r.Notes != "- One" {
		t.Fatal(r, err)
	}
	for _, bad := range []string{strings.Replace(raw, "v0.1.4", "../bad", 1), strings.Replace(raw, "sha256", "none", 1), strings.Replace(raw, "uploaded", "pending", 1), strings.Replace(raw, archive, "wrong.zip", 1)} {
		if _, err = parseRelease([]byte(bad)); err == nil {
			t.Fatal("bad release accepted")
		}
	}
}

type transportFunc func(*http.Request) (*http.Response, error)

func (f transportFunc) RoundTrip(req *http.Request) (*http.Response, error) {
	return f(req)
}

func mockGitHub(t *testing.T, fn transportFunc) {
	t.Helper()
	old, oldGet := client.Transport, get
	t.Cleanup(func() {
		client.Transport = old
		get = oldGet
	})
	get = nativeGet
	client.Transport = fn
}

func response(status int, body string) *http.Response {
	return &http.Response{StatusCode: status, Header: make(http.Header), Body: io.NopCloser(strings.NewReader(body)), ContentLength: -1}
}

func TestAnonymousInstall(t *testing.T) {
	t.Chdir(t.TempDir())
	t.Setenv("PATH", t.TempDir())
	r, path := fixture(t, runtime.GOOS == "windows", "v1.2.3", "")
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	meta := fmt.Sprintf(`{"tag_name":"v1.2.3","published_at":"2026-12-12T00:00:00Z","assets":[{"name":%q,"state":"uploaded","size":%d,"digest":"sha256:%s"}]}`, archive, len(data), r.Hash)
	mockGitHub(t, func(req *http.Request) (*http.Response, error) {
		if req.Header.Get("Authorization") != "" || req.Header.Get("Cookie") != "" || req.Header.Get("User-Agent") == "" {
			t.Fatal("expected anonymous request with a user agent")
		}
		switch req.URL.String() {
		case "https://api.github.com/repos/" + repo + "/releases/latest":
			return response(200, meta), nil
		case "https://github.com/" + repo + "/releases/download/v1.2.3/" + archive:
			redirect := response(302, "")
			redirect.Header.Set("Location", "https://release-assets.githubusercontent.com/build")
			return redirect, nil
		case "https://release-assets.githubusercontent.com/build":
			return response(200, string(data)), nil
		default:
			t.Fatal("unexpected request", req.URL)
			return nil, nil
		}
	})
	var e Event
	if err := e.run("install", r.Tag, func() {}); err != nil {
		t.Fatal(err)
	}
	if !e.Current.valid() || e.Current.Tag != r.Tag || e.Received != int64(len(data)) {
		t.Fatal("install failed")
	}
}

func TestUnusableDownloads(t *testing.T) {
	for _, tc := range []struct {
		name           string
		code           int
		body, location string
	}{
		{"rate limit", 429, "", ""},
		{"partial", 206, "abc", ""},
		{"short", 200, "ab", ""},
		{"oversized", 200, "abcd", ""},
		{"unexpected redirect", 302, "", "https://example.org/file"},
		{"insecure redirect", 302, "", "http://release-assets.githubusercontent.com/file"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			mockGitHub(t, func(req *http.Request) (*http.Response, error) {
				if req.URL.Hostname() != "github.com" {
					t.Fatal("followed unexpected redirect")
				}
				resp := response(tc.code, tc.body)
				resp.Header.Set("Location", tc.location)
				return resp, nil
			})
			dst, err := os.CreateTemp(t.TempDir(), "archive")
			if err != nil {
				t.Fatal(err)
			}
			defer dst.Close()
			if download(&Release{Tag: "v1.2.3", Size: 3}, dst, func(int64) {}) == nil {
				t.Fatal("accepted unusable download")
			}
		})
	}
}
