module github.com/ivanizag/macintoshql

go 1.26.0

require github.com/ivanizag/izmac v0.0.0

require (
	github.com/ivanizag/iz68000 v1.0.1 // indirect
	github.com/sfiera/multitalk v0.2.0 // indirect
	golang.org/x/image v0.31.0 // indirect
	golang.org/x/net v0.59.0 // indirect
	golang.org/x/sys v0.48.0 // indirect
	golang.org/x/text v0.42.0 // indirect
)

// izmac from its working copy beside this one, until the hooks of
// https://github.com/ivanizag/izmac/pull/55 are in a release
replace github.com/ivanizag/izmac => ../izmac
