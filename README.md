# backrest-deb

Debian packaging for [backrest](https://github.com/garethgeorge/backrest),
built on OBS (`home:polter:devass/backrest`) straight from this repo via
scm-sync. The upstream source is the `backrest/` git submodule; everything
else the offline build needs is either committed (`webui-dist/`) or fetched
by OBS from the top-level `go.sum` (Go modules, the Go toolchain, restic).

Clone with `git clone --recurse-submodules`.

## Bumping to a new upstream release

```sh
git switch -c bump-1.15.0
debian/bump.sh 1.15.0
# review the diff, add notable changes to debian/changelog
git add -A && git commit -m "Bump upstream to v1.15.0"
git push -u origin HEAD && gh pr create --fill
```

OBS test-builds the pull request. Merging it to `main` rebuilds and publishes
the package.

The script updates the submodule, the Go version, `go.sum`, `webui-dist/` and
the changelog. The restic version follows the submodule. Node and pnpm are
pinned in `debian/update-webui.sh` and only need a bump when upstream's web UI
stops building with them.

## Local build

The build needs `build-gomodcache/`, which OBS fetches from `go.sum`. `osc`
downloads the same assets, so build locally through it:

```sh
osc co home:polter:devass backrest && cd home:polter:devass/backrest
osc build Debian_13 x86_64
```
