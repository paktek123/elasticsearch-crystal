# elasticsearch-crystal

Elasticsearch client shard for Crystal, originally ported from the Ruby client. Targets
current Elasticsearch (CI runs 8.19, 9.5 and 9.6) and Crystal `>= 1.0.0, < 2.0.0`.

## Commands

```
shards install
crystal tool format --check src test
crystal build --no-codegen src/elasticsearch/api.cr
crystal spec test/unit/*_test.cr test/unit/*_spec.cr test/unit/actions/*_spec.cr   # no cluster needed
make run-test                                                                     # integration, needs ES on localhost:9250
make e2e-test                                                                     # sample app in e2e/, same cluster as run-test
make run-secure-test                                                              # TLS/auth/security specs, needs a secured ES (see README)
crystal run scripts/api_coverage.cr                                               # regenerates API_COVERAGE.md (needs network)
```

- Pass spec files explicitly: `crystal spec <dir>` only picks up `*_spec.cr`, and most specs here are `*_test.cr`.
- `crystal build --no-codegen` does not type-check methods nothing calls. Compile or run specs that call your code.
- To start a local cluster, see "Contribute" in `README.md`. If you can't, say in the PR that integration specs were not run.

## Layout

- `src/elasticsearch/api.cr`: the root `Client` and one accessor per namespace.
- `src/elasticsearch/api/namespace/common.cr`: the HTTP transport (`perform_request`) and settings.
- `src/elasticsearch/api/namespace/<ns>.cr`: the namespace client class.
- `src/elasticsearch/api/actions/<ns>/<endpoint>.cr`: one file per endpoint (root APIs sit in `actions/`).
- `test/integration/<ns>/`: specs against a real cluster. `test/unit/`: offline specs, using `support/fake_transport.cr`.

## Adding an endpoint

Copy a neighbouring action, such as `actions/ingest/get_pipeline.cr`: check required arguments,
whitelist query params in `valid_params`, build the path with `Utils`, call `perform_request`.
Take paths, methods and params from
[elasticsearch-specification](https://github.com/elastic/elasticsearch-specification).

A new namespace also needs: the namespace file, an `include` and accessor in `api.cr`, a fake in
`test/unit/support/fake_transport.cr`, and its directory added to the `run-test` loop in the `Makefile`
(otherwise CI silently skips its specs).

Add an integration spec, a unit spec for the request shape, and a `CHANGELOG.md` entry under
`[Unreleased]`. Don't edit `API_COVERAGE.md` by hand.

## Workflow

- `master` is protected: work on a branch and open a PR. The `CI passed` check must be green.
- Agents pick up issues labelled `agent-ready` that have no open PR. Leave `epic` and `needs-human` issues alone.
- Keep PRs focused (about 300 changed lines); split bigger work into separate issues.
- Before pushing a merge of `master`, rerun the specs: conflict resolution has dropped code here before.
- This repository is public. Don't describe unfixed security weaknesses in issues, PRs or commits.
