# frontseat-action

Readies a runner, GitHub-hosted or the workspace's own, to run [frontseat](https://github.com/frontseat-dev/frontseat).

The workflow that uses it is the repository's own: it keeps the triggers,
the decision whether a run releases, and which of the runner's manifests a
job names; the action does the rest:

```yaml
jobs:
  ship:
    runs-on: zero
    env:
      FRONTSEAT_WORKSPACE: /etc/frontseat/zero/workspace.yaml
    steps:
      - uses: frontseat-dev/frontseat-action@v2
        with:
          release: ${{ github.event_name == 'workflow_dispatch' && inputs.release }}
```

frontseat runs on the grid the runner gives it, any REAPI grid, and the
action readies the runner for it. The grid is the runner's: a workspace
manifest (`frontseat`'s `.frontseat/workspace.yaml` format, naming a `grid`
and no repositories) the runner's image holds, named by
`FRONTSEAT_WORKSPACE` where a runner holds several, or found at
`/etc/frontseat/workspace.yaml`. The repository's `frontseat.yaml` names
no grid. What the runner needs to reach that grid, a VPN client for one,
is the runner's or the workflow's own, in steps before the action. The
action:

1. checks the repository out with its history and tags;
2. installs the repository's mise toolchain, frontseat included, with
   the mise the repository names: the `min_version` at the top of its
   root `mise.toml` (or `.mise.toml`, or a config under `mise/`,
   `.mise/` or `.config/`), `min_version = "2026.8.12"` or a table's
   `hard` version. It must be an exact version, and the action installs
   exactly that mise. Without one, the action installs the newest mise,
   as before, and warns; frontseat's mise plugin reports the missing
   `min_version` with its `exact-version` rule;
3. reads the grid the runner gives the run, as frontseat finds it: the
   manifest `FRONTSEAT_WORKSPACE` names (a name the runner does not hold
   fails the job), else the box's `.frontseat/workspace.yaml`, else
   `/etc/frontseat/workspace.yaml`; a manifest naming no grid, or none,
   is the embedded grid. It reads the manifest with yq, which mise runs at
   a pinned version, so a runner needs only mise and bash;
4. without a grid address, frees disk, since the embedded grid then runs
   on the runner and will not start an action with less than 8 GiB free;
5. readies the sandbox: the embedded grid confines every action under
   bubblewrap, and effects such as publishes run on an embedded grid of
   their own even when a remote grid builds. A runner that has `bwrap` is
   left as it is; where it is missing and `apt-get` exists, the action
   installs it and allows the user namespaces it needs; anywhere else it
   fails, and the runner's image must carry bubblewrap;
6. restores the workspace's memos and frontseat's plugins and, without a
   named grid, the embedded grid's store, and saves them after the job. A
   runner that keeps its caches on volumes from job to job says so by
   setting `FRONTSEAT_STATE_DIR` in its environment, where frontseat then
   keeps the memos, with the plugins in the user cache beside it and
   mise's tools on a volume of their own; there the action restores and
   saves none of them, the toolchain's cache included;
7. runs `frontseat verify`, then `frontseat publish` when `release` is
   `true`, logged in to `ghcr.io` with `github-token` first: the publish's
   tools push with the Docker config's credentials, and the action writes
   them to a config of the job's own, beside what the runner's holds. The
   workflow grants the token `packages: write` (the github plugin's
   `permissions`).

## Record a named workspace

Enable `workspace: "true"` on a trusted runner that has already checked out
the intended revisions and started a named workspace daemon. Install the
matching Enterprise `frontseat` launcher on PATH and initialize an approved
catalog on persistent storage. The runner owns the daemon and its token file.
Keep these resources out of untrusted jobs.

Pin the action to a revision containing workspace support. Replace
`<commit>` below with that revision.

```yaml
- uses: frontseat-dev/frontseat-action@<commit>
  id: recorded
  with:
    workspace: "true"
    checkout-state: ${{ env.CHECKOUT_STATE }}
    daemon-url: ${{ env.DAEMON_URL }}
    token-file: ${{ env.DAEMON_TOKEN_FILE }}
```

This starts a full committed workspace build and records its graph on success.
In this mode the action skips its usual repository checkout, setup, caches,
verify, publish and daemon shutdown. Keep any separate test gates in the
calling workflow. The daemon operates on its own workspace, so ensure it
holds the intended job's source before calling the action.

| Goal | Additional inputs | `steps.recorded.outputs.id` |
|---|---|---|
| Record a build | None | Build ID |
| Start and record a release | `release: "true"` and `entity: gateway` | Release ID |
| Import a successful release | `release-id: rel_123` | Release ID |

Starting a release can push tags. Use it only in an authorized release job.
Import reads the original release and its production build without starting
another build or release. Import while the daemon still retains both.
A developer with access to the recorded catalog can restore a version
with `frontseat checkout gateway@1.4.0`.

## Standard workflow inputs

| name | default | |
|---|---|---|
| `release` | `false` | Publish after verifying. |
| `github-token` | the job's token | The token tools are installed with from GitHub releases, and a publish uses for the forge and GitHub's registry. |
| `working-directory` | `.` | Directory holding `frontseat.yaml` and `mise.toml`. |
| `free-disk` | `true` | Remove preinstalled toolchains frontseat never uses, when the grid is the embedded one. Turn it off on a self-hosted runner. |
| `cache` | `true` | Restore and save the memos, the plugins and their compiled wasm, and the embedded grid's store. and mise's tools. On a runner that sets `FRONTSEAT_STATE_DIR`, only the store. |

Workarounds the action carries are in [HACKS.md](HACKS.md).
