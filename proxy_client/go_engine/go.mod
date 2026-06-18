module proxyclient/go_engine

go 1.22

// Pin to a tagged mihomo release rather than `latest`/a branch — the
// internal executor/statistic APIs do shift between releases.
// Check https://github.com/MetaCubeX/mihomo/tags and update this, then
// run `go mod tidy` to resolve the matching transitive deps.
require github.com/metacubex/mihomo v1.18.8
