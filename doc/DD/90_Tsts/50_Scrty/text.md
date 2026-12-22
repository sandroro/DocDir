# Security Checks

The checks `workflows` and `secrets` are part of `checks`:

* `workflows` checks the GitHub workflows with `actionlint`, the workflows and the Dependabot configuration with `zizmor` (persona `pedantic`) and the scripts of the image workflows with `shellcheck`.
* `secrets` searches the sources for credentials with `gitleaks`.

The workflows follow these rules, `zizmor` reports violations:

* Actions are pinned to a commit, the version is noted as comment.
* The workflow token has no permissions by default, each job requests the permissions it needs, with a comment why.
* `actions/checkout` does not store the token in `.git/config`.
* Values of events are passed to scripts as environment variables, not as `${{ }}` expressions.
* Signing is a job of its own, the job which builds has no permission for it.
* Workflows which publish do not restore caches, the workflow `image` builds without the Nix cache.

The workflow `security` searches the lock files of the Rust and Node packages (`Cargo.lock`, `yarn.lock`) for known vulnerabilities with `osv-scanner`.
It needs network access and is not part of `checks`.
It runs for each pull request, each push to `main` and `develop` and weekly.
Accepted findings are listed with a reason in `osv-scanner.toml`.

Dependabot proposes updates of the actions weekly and of the Rust dependencies monthly as pull requests to `develop`, see `.github/dependabot.yml`.
New releases wait 7 days before they are proposed.
Updates of nixpkgs and of the Node packages need new hashes and golden files and are done by hand.
