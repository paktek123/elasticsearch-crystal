# Test cluster URL (ES_CRYSTAL_TEST_URL, default http://localhost:9250) is read by test/spec_helper.cr.
.PHONY: install format build unit-test unit-test-strict unit-test-mt api-coverage run-secure-test run-test yaml-tests yaml-tests-secured yaml-tests-checkout e2e-test

install:
	shards install

format:
	crystal tool format --check src test

build:
	crystal build --no-codegen src/elasticsearch/api.cr

# Offline unit specs; no Elasticsearch needed. Every *_test.cr and *_spec.cr under
# test/unit/ (any depth) is picked up, so new files need no Makefile edit. The
# recipe is a single command, so make fails if any spec fails.
unit-test:
	crystal spec $$(find test/unit -type f \( -name '*_test.cr' -o -name '*_spec.cr' \) | sort)

# The same unit specs, failing on compiler warnings (e.g. deprecations); used on Crystal latest in CI.
unit-test-strict:
	crystal spec --error-on-warnings $$(find test/unit -type f \( -name '*_test.cr' -o -name '*_spec.cr' \) | sort)
# Regenerates API_COVERAGE.md from the spec (needs network). ARGS is passed to the script,
# e.g. make api-coverage ARGS="--branch 8.19".
api-coverage:
	crystal run scripts/api_coverage.cr -- $(ARGS)

# The same unit specs with multi-threading and execution contexts enabled (Crystal 1.22+).
unit-test-mt:
	crystal spec -Dpreview_mt -Dexecution_context $$(find test/unit -type f \( -name '*_test.cr' -o -name '*_spec.cr' \) | sort)

# Requires a secured cluster (see README "Contribute"); specs are pending unless ELASTIC_PASSWORD is set.
run-secure-test:
	@status=0; for dir in secured security; do \
		echo "== $$dir"; crystal spec test/integration/$$dir/*.cr || status=1; \
	done; exit $$status

# Requires Elasticsearch listening on localhost:9250 (see README "Contribute").
# Explicit file globs are needed: `crystal spec <dir>` only picks up *_spec.cr
# files, and these specs are named *_test.cr.
run-test:
	@status=0; for dir in actions async_search autoscaling cat cluster connector dsl dangling_indices encryption enrich eql esql features fleet graph helpers ilm indices ingest inference license logstash migration ml nodes prometheus query_rules rollup search_application shutdown searchable_snapshots simulate slm snapshot streams synonyms tasks text_structure transform sql watcher xpack; do \
		echo "== $$dir"; crystal spec test/integration/$$dir/* || status=1; \
	done; exit $$status

# A sample application (e2e/) that installs this shard as a dependency. Needs the same cluster as run-test.
e2e-test:
	cd e2e && shards install && crystal spec --verbose

# Runs the enabled tests of elastic/elasticsearch-clients-tests (see test/yaml/core_spec.cr) against
# the integration cluster, which they wipe. Set ES_BRANCH to the branch matching its version.
ES_BRANCH ?= 9.6
yaml-tests: yaml-tests-checkout
	YAML_TESTS_DIR=tmp/elasticsearch-clients-tests/tests crystal spec test/yaml/core_spec.cr

# The security tests; needs a secured cluster, like run-secure-test.
yaml-tests-secured: yaml-tests-checkout
	YAML_TESTS_DIR=tmp/elasticsearch-clients-tests/tests crystal spec test/yaml/secured_spec.cr

yaml-tests-checkout:
	rm -rf tmp/elasticsearch-clients-tests
	git clone --quiet --depth 1 --branch "$(ES_BRANCH)" https://github.com/elastic/elasticsearch-clients-tests tmp/elasticsearch-clients-tests
