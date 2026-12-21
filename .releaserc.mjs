/**
 * Lockstep versioning: one semantic version for all packages, written as PVP
 * (0.<semver>) into _common.yaml and the cerulean-core pins by scripts/bump-version.sh.
 * semantic-release-haddock-since is not used: it handles a single package and its
 * @since comments would be wiped by schema/refresh.sh, which regenerates all sources.
 * @type {import('semantic-release').GlobalConfig}
 */
export default {
  branches: ["main"],
  tagFormat: "${version}",
  plugins: [
    [
      "@semantic-release/commit-analyzer",
      {
        preset: "conventionalcommits",
        releaseRules: [{ type: "docs", release: "patch" }],
      },
    ],
    "@semantic-release/release-notes-generator",
    [
      "@semantic-release/changelog",
      {
        changelogFile: "CHANGELOG.md",
        changelogTitle: "Changelog",
      },
    ],
    [
      "@semantic-release/exec",
      { prepareCmd: "scripts/bump-version.sh ${nextRelease.version}" },
    ],
    [
      "@semantic-release/git",
      {
        assets: ["_common.yaml", "cerulean-*/package.yaml", "cerulean-*/README.md", "cerulean-*/CHANGELOG.md", "CHANGELOG.md"],
      },
    ],
    "@semantic-release/github",
  ],
}
