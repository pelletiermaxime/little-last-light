package main

import (
	"archive/tar"
	"archive/zip"
	"compress/gzip"
	"crypto/sha256"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"strings"
)

const (
	maxArchive  = 256 << 20
	maxExpanded = 512 << 20
)

func platform(windows bool) (string, string) {
	if windows {
		return "little-last-light-windows-x86_64.zip", "little-last-light.exe"
	}
	return "little-last-light-linux-x86_64.tar.gz", "little-last-light.x86_64"
}

var archive, binary = platform(runtime.GOOS == "windows")

func digest(path string) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()
	h := sha256.New()
	_, err = io.Copy(h, f)
	return fmt.Sprintf("%x", h.Sum(nil)), err
}

// Both archives contain a flat directory. Only write known regular files
// using our own permissions, never paths or modes supplied by the archive.
func unpack(path, dir, tag string, windows bool) error {
	_, exe := platform(windows)
	allowed := map[string]bool{exe: true, "version.txt": true, "LICENSE.txt": true,
		"THIRD_PARTY_NOTICES.txt": true, "README.md": true, "little-last-light-source.zip": true}
	remaining := int64(maxExpanded)
	extract := func(name string, size int64, src io.Reader) error {
		name = strings.TrimPrefix(name, "./")
		if !allowed[name] || size < 0 || size > remaining {
			return errors.New("unexpected archive entry")
		}
		delete(allowed, name)
		remaining -= size
		mode := os.FileMode(0600)
		if name == exe {
			mode = 0700
		}
		f, err := os.OpenFile(filepath.Join(dir, name), os.O_CREATE|os.O_EXCL|os.O_WRONLY, mode)
		if err != nil {
			return err
		}
		n, err := io.Copy(f, io.LimitReader(src, size+1))
		closeErr := f.Close()
		if err != nil || n != size {
			return errors.New("incomplete archive entry")
		}
		return closeErr
	}
	if windows {
		z, err := zip.OpenReader(path)
		if err != nil {
			return err
		}
		defer z.Close()
		for _, item := range z.File {
			if !item.Mode().IsRegular() {
				return errors.New("unexpected file type")
			}
			r, err := item.Open()
			if err != nil {
				return err
			}
			err = extract(item.Name, int64(item.UncompressedSize64), r)
			r.Close()
			if err != nil {
				return err
			}
		}
	} else {
		f, err := os.Open(path)
		if err != nil {
			return err
		}
		defer f.Close()
		gz, err := gzip.NewReader(f)
		if err != nil {
			return err
		}
		defer gz.Close()
		t := tar.NewReader(io.LimitReader(gz, maxExpanded+1<<20))
		for {
			h, err := t.Next()
			if err == io.EOF {
				break
			}
			if err != nil {
				return err
			}
			if h.Typeflag == tar.TypeDir && h.Name == "./" {
				continue
			}
			if h.Typeflag != tar.TypeReg {
				return errors.New("unexpected file type")
			}
			if err = extract(h.Name, h.Size, t); err != nil {
				return err
			}
		}
	}
	v, err := os.ReadFile(filepath.Join(dir, "version.txt"))
	if err != nil || "v"+strings.TrimSpace(string(v)) != tag {
		return errors.New("wrong build version")
	}
	stat, err := os.Stat(filepath.Join(dir, exe))
	if err != nil || stat.Size() == 0 {
		return errors.New("missing game")
	}
	return nil
}
