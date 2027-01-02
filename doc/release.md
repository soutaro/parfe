# Releasing Parfe

A release is a pull request and one workflow run, as those of Steep and RBS are. The tag, the gem, and the GitHub release are made by the `Release gem` workflow, so nothing is built or pushed from a laptop.

| Version | CHANGELOG section | GitHub release |
| --- | --- | --- |
| `X.Y.Z` | What changed since the previous `X.Y.Z`, the prereleases included | Published |
| `X.Y.Z.pre.N` | What changed since `X.Y.Z.pre.N-1` | Published, marked as a prerelease |
| `X.Y.Z.dev.N` | None | None |

## Prerequisites

The workflow pushes the gem as a trusted publisher, which is registered on RubyGems.org for this repository and `release.yml`, without an environment. Who releases needs write access to the repository only.

Before the first release, when RubyGems.org does not have the gem yet, it is registered as a [pending trusted publisher](https://rubygems.org/profile/oidc/pending_trusted_publishers), by the account of `owner` in `release.yml`.

## Steps

### 1. Prepare the release

Open a pull request with:

- `spec/version.parfe`: the version being released. Run `bundle exec rake compile` after it, which writes it to `lib/parfe`, and `bundle install`, which writes it to `Gemfile.lock`.
- `CHANGELOG.md`: a section for the version, `## X.Y.Z (YYYY-MM-DD)`, right under the `# CHANGELOG` heading. The date is the day when the gem is released.

Label it `skip-changelog`, so that the changelog of the next release does not have it.

`bundle exec rake gem:changelog` prints the pull requests that were merged since the last release, and `rake gem:changelog:json` prints them with their files and bodies. Set the version first, as it tells where the list starts, or pass the version before it, `rake 'gem:changelog[0.1.0]'`. There is no version before 0.1.0, so its section is written by hand.

A person reviews the pull request and merges it: its merge commit is what step 2 releases, and that cannot be taken back.

### 2. Run the `Release gem` workflow

Run [`release.yml`](../.github/workflows/release.yml) from the Actions tab:

| Input | Value |
| --- | --- |
| `commit` | The full 40-character SHA of the merge commit |
| `version` | `X.Y.Z`, without the leading `v` |
| `dry_run` | Checked, it stops before the tag, and publishes nothing |

It stops before it builds anything unless a branch has the commit, the commit has the version, `CHANGELOG.md` starts with a section of the version with its date, and the tag `vX.Y.Z` does not exist. Then it:

- builds the gem, and checks the files that it has,
- installs it as a user does, and checks a project that is proved and one that is not,
- uploads the gem as an artifact, where a dry run ends,
- pushes the tag `vX.Y.Z`, pushes the gem to RubyGems.org, and publishes the GitHub release with the section of `CHANGELOG.md`.
