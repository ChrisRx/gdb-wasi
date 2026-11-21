// Command gdbwasi runs gdb.wasm under wazero: WASI with the host's root
// mounted at /, and the "gdbwasi" host module, sockets from
// go.chrisrx.dev/pywasi/wasisock and terminals from wasiterm. It is the
// reference host for testing a build; yaroze debug has its own.
//
//	gdbwasi dist/gdb.wasm [gdb arguments]
//
// WASI starts the guest in /, so GDB is told to change to this directory
// (--cd), and relative paths given to it work as they would for a GDB on
// the host.
package main

import (
	"context"
	"crypto/rand"
	"errors"
	"fmt"
	"os"

	"github.com/ChrisRx/wazero"
	"github.com/ChrisRx/wazero/api"
	"github.com/ChrisRx/wazero/experimental"
	"github.com/ChrisRx/wazero/imports/wasi_snapshot_preview1"
	"github.com/ChrisRx/wazero/sys"

	"go.chrisrx.dev/pywasi/wasisock"
	"go.chrisrx.dev/pywasi/wasiterm"
)

func main() {
	if err := run(os.Args[1], os.Args[2:]); err != nil {
		var exit *sys.ExitError
		if errors.As(err, &exit) {
			os.Exit(int(exit.ExitCode()))
		}
		fmt.Fprintln(os.Stderr, "gdbwasi:", err)
		os.Exit(1)
	}
}

func run(path string, args []string) error {
	ctx := context.Background()
	wasm, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	cache, err := wazero.NewCompilationCacheWithDir(os.Getenv("HOME") + "/.cache/gdbwasi")
	if err != nil {
		return err
	}
	r := wazero.NewRuntimeWithConfig(ctx, wazero.NewRuntimeConfig().
		WithCompilationCache(cache).
		WithDebugInfoEnabled(false).
		WithCoreFeatures(api.CoreFeaturesV2|experimental.CoreFeaturesExceptionHandling))
	defer r.Close(ctx)
	wasi_snapshot_preview1.MustInstantiate(ctx, r)
	b := r.NewHostModuleBuilder("gdbwasi")
	wasisock.Export(b, wasisock.Policy{Enabled: true})
	wasiterm.Export(b)
	if _, err := b.Instantiate(ctx); err != nil {
		return err
	}
	compiled, err := r.CompileModule(ctx, wasm)
	if err != nil {
		return err
	}
	wd, _ := os.Getwd()
	cfg := wazero.NewModuleConfig().
		WithName("").
		WithArgs(append([]string{"gdb", "--cd=" + wd}, args...)...).
		WithFSConfig(wazero.NewFSConfig().WithDirMount("/", "/")).
		WithEnv("PWD", wd).
		WithEnv("HOME", os.Getenv("HOME")).
		WithEnv("TERM", os.Getenv("TERM")).
		WithStdin(os.Stdin).WithStdout(os.Stdout).WithStderr(os.Stderr).
		WithSysWalltime().WithSysNanotime().WithSysNanosleep().
		WithRandSource(rand.Reader)
	ctx, restore := wasiterm.With(ctx, os.Stdin, os.Stdout, os.Stderr)
	defer restore()
	_, err = r.InstantiateModule(ctx, compiled, cfg)
	return err
}
