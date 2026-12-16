package main

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"regexp"
	"runtime"
	"strings"
	"time"
)

const repo = "pelletiermaxime/little-last-light"
const setupAsset = "little-last-light-setup-windows-x86_64.exe"

var version = regexp.MustCompile("^v(0|[1-9][0-9]{0,7})[.](0|[1-9][0-9]{0,7})[.](0|[1-9][0-9]{0,7})$")

type Release struct {
	Tag, Date, Notes string
	Size             int64
	Hash             string
	setup            *Release // Only from the live API, never loaded from installed.json.
}

func newer(a, b string) bool {
	if alpha() {
		var next, installed int
		fmt.Sscanf(a, "v1.0.0-alpha.%d", &next)
		fmt.Sscanf(b, "v1.0.0-alpha.%d", &installed)
		return next > installed
	}
	var x, y [3]int
	fmt.Sscanf(a, "v%d.%d.%d", &x[0], &x[1], &x[2])
	fmt.Sscanf(b, "v%d.%d.%d", &y[0], &y[1], &y[2])
	for i := range x {
		if x[i] != y[i] {
			return x[i] > y[i]
		}
	}
	return false
}

// Release metadata is public. Only archive requests follow redirects to
// GitHub's asset CDN. Neither request has credentials or relies on a CLI.
var client = &http.Client{
	CheckRedirect: func(req *http.Request, via []*http.Request) error {
		host := req.URL.Hostname()
		if len(via) > 5 || via[0].URL.Hostname() != "github.com" ||
			req.URL.Scheme != "https" || req.URL.User != nil ||
			(host != "github.com" && !strings.HasSuffix(host, ".githubusercontent.com")) {
			return errors.New("unexpected release redirect")
		}
		return nil
	},
}

var get = nativeGet

func init() {
	// Prefer the desktop's system downloader on Linux when present. Windows
	// and minimal Linux installs use the built-in HTTPS client.
	if runtime.GOOS == "linux" {
		if info, err := os.Stat("/usr/bin/curl"); err == nil && info.Mode()&0111 != 0 {
			get = systemGet
		}
	}
}

func systemGet(ctx context.Context, url string) (io.ReadCloser, error) {
	// Disable user curl settings so downloads are anonymous. Only follow
	// redirects for the archive, whose digest comes from the fixed API URL.
	redirects := "0"
	if strings.HasPrefix(url, "https://github.com/"+repo+"/releases/download/") {
		redirects = "5"
	}
	cmd := exec.CommandContext(ctx, "/usr/bin/curl", "-q", "--silent", "--fail",
		"--proto", "=https", "--proto-redir", "=https", "--location", "--max-redirs", redirects,
		"--user-agent", "Little-Last-Light-Launcher", url)
	reader, writer := io.Pipe()
	cmd.Stdout = writer
	if err := cmd.Start(); err != nil {
		return nativeGet(ctx, url)
	}
	go func() { writer.CloseWithError(cmd.Wait()) }()
	return reader, nil
}

func nativeGet(ctx context.Context, url string) (io.ReadCloser, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("User-Agent", "Little-Last-Light-Launcher")
	resp, err := client.Do(req)
	if err != nil {
		return nil, errors.New("Cannot reach GitHub. Check your connection and try again.")
	}
	if resp.StatusCode != http.StatusOK {
		resp.Body.Close()
		switch resp.StatusCode {
		case http.StatusForbidden, http.StatusTooManyRequests:
			return nil, errors.New("GitHub is limiting requests. Try again later.")
		default:
			return nil, fmt.Errorf("GitHub returned HTTP %d. Try again later.", resp.StatusCode)
		}
	}
	return resp.Body, nil
}

func latest() (*Release, error) {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	var body io.ReadCloser
	var err error
	if alpha() {
		body, err = privateGitHub(ctx, "api", "--hostname", "github.com", "repos/"+alphaRepo+"/releases/latest")
	} else {
		body, err = get(ctx, "https://api.github.com/repos/"+repo+"/releases/latest")
	}
	if err != nil {
		return nil, err
	}
	defer body.Close()
	const maxMetadata = 2 << 20
	raw, err := io.ReadAll(io.LimitReader(body, maxMetadata+1))
	if err != nil && alpha() {
		return nil, errAlphaAccess
	}
	if err != nil || len(raw) > maxMetadata {
		return nil, errors.New("Could not check GitHub for updates. Try again later.")
	}
	return parseRelease(raw)
}

func parseRelease(raw []byte) (*Release, error) {
	var src struct {
		Tag               string    `json:"tag_name"`
		Published         time.Time `json:"published_at"`
		Body              string
		Draft, Prerelease bool
		Assets            []struct {
			Name, Digest, State string
			Size                int64
		}
	}
	if json.Unmarshal(raw, &src) != nil || !validTag(src.Tag) || src.Draft || src.Prerelease || src.Published.IsZero() {
		return nil, errors.New("GitHub returned invalid release information.")
	}
	var game, setup *Release
	for _, a := range src.Assets {
		if (a.Name != archive && a.Name != setupName()) || a.State != "uploaded" {
			continue
		}
		hash, ok := strings.CutPrefix(a.Digest, "sha256:")
		decoded, err := hex.DecodeString(hash)
		if !ok || err != nil || len(decoded) != sha256.Size || a.Size <= 0 || a.Size > maxArchive {
			continue
		}
		if a.Name == setupName() {
			setup = &Release{Tag: src.Tag, Size: a.Size, Hash: hash}
			continue
		}
		notes := strings.ReplaceAll(src.Body, "\r", "")
		if _, changes, found := strings.Cut(notes, "## Changes\n"); found {
			notes = changes
		}
		notes, _, _ = strings.Cut(notes, "\n## Downloads")
		game = &Release{Tag: src.Tag, Date: src.Published.UTC().Format("2 January 2006"), Notes: strings.TrimSpace(notes), Size: a.Size, Hash: hash}
	}
	if game != nil {
		game.setup = setup
		return game, nil
	}
	return nil, errors.New("No verified download for this platform yet. Try again shortly.")
}

func download(r *Release, dst *os.File, progress func(int64)) error {
	return downloadAsset(archive, r, dst, progress)
}

func downloadAsset(name string, r *Release, dst *os.File, progress func(int64)) error {
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
	defer cancel()
	var body io.ReadCloser
	var err error
	if alpha() {
		body, err = privateGitHub(ctx, "release", "download", r.Tag, "--repo", "github.com/"+alphaRepo, "--pattern", name, "--output", "-")
	} else {
		body, err = get(ctx, "https://github.com/"+repo+"/releases/download/"+r.Tag+"/"+name)
	}
	if err != nil {
		return err
	}
	defer body.Close()
	// Bound chunked responses too, even if the server omits Content-Length.
	reader := io.LimitReader(body, r.Size+1)
	last := time.Time{}
	buf := make([]byte, 64<<10)
	var total int64
	for {
		n, readErr := reader.Read(buf)
		total += int64(n)
		if total > r.Size {
			return errors.New("The download exceeded the expected size.")
		}
		if n > 0 {
			if _, err := dst.Write(buf[:n]); err != nil {
				return errors.New("Cannot save the download. Check free disk space.")
			}
			if time.Since(last) > 120*time.Millisecond || total == r.Size {
				progress(total)
				last = time.Now()
			}
		}
		if readErr == io.EOF && total == r.Size {
			return nil
		}
		if readErr != nil {
			return errors.New("Download interrupted. Check your connection and retry.")
		}
	}
}
