# Contributing

## Commits and releases

This repository uses [Conventional
Commits](https://www.conventionalcommits.org/en/v1.0.0/) to generate versions
with [Semantic Release](https://github.com/semantic-release/semantic-release),
so make sure your commits are compliant. Pull requests are rebased, not
squashed, so make sure your commits make sense as well. Releases bump every
package to the same version (`scripts/bump-version.sh`); `just candidate` and
`just release` upload them to Hackage.

## Regenerating

Sources under `cerulean-*/lib` and `schema/*.json` are generated, do not edit
them. Requires `java`, `jq` and `curl`.

```sh
just gen                      # all services
schema/refresh.sh compute     # one service
```

The generator version and the specs commit are pinned in `schema/refresh.sh`;
the `schema-refresh` workflow bumps the specs commit and opens a pull request.
To add a service, add a row to the `services` table in that script and the
package to the `stack*.yaml` files.

## Checks

Make sure your build passes using [Stack](https://docs.haskellstack.org/en/stable/),
`stack build` (also with `--stack-yaml stack-lts-22.yaml` / `stack-lts-23.yaml`).

CI checks formatting with
[fourmolu](https://github.com/fourmolu/fourmolu) (configuration in `fourmolu.yaml`)
and lints with [hlint](https://github.com/ndmitchell/hlint) (`.hlint.yaml`).
