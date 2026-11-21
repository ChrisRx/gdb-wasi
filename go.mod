module go.chrisrx.dev/gdb-wasi

go 1.27.3

require (
	github.com/ChrisRx/wazero v0.0.0-20261116205937-3f122248aff2
	go.chrisrx.dev/pywasi v0.0.0
)

require (
	golang.org/x/sys v0.44.0 // indirect
	golang.org/x/term v0.43.0 // indirect
)

// wasisock and wasiterm are not in a pywasi release yet.
replace go.chrisrx.dev/pywasi => ../pywasi
