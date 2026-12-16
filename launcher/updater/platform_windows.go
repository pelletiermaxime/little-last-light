package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
)

func hideConsole(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
}

func managedInstall() bool {
	exe, err := os.Executable()
	dir := filepath.Join(os.Getenv("LOCALAPPDATA"), "Programs", appName())
	if err != nil || !strings.EqualFold(filepath.Dir(exe), dir) {
		return false
	}
	_, err = os.Stat(filepath.Join(dir, "Uninstall.exe"))
	return err == nil
}

func lock(path string) (*os.File, error) {
	name, err := syscall.UTF16PtrFromString(path)
	if err != nil {
		return nil, err
	}
	h, err := syscall.CreateFile(name, syscall.GENERIC_WRITE, 0, nil, syscall.OPEN_ALWAYS, syscall.FILE_ATTRIBUTE_NORMAL, 0)
	if err != nil {
		return nil, err
	}
	return os.NewFile(uintptr(h), path), nil
}
