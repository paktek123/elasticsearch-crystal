# Test cluster URL (ES_CRYSTAL_TEST_URL, default http://localhost:9250) is read by test/spec_helper.cr.
.PHONY: install format build unit-test unit-test-mt run-test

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

# The same unit specs with multi-threading and execution contexts enabled (Crystal 1.22+).
unit-test-mt:
	crystal spec -Dpreview_mt -Dexecution_context $$(find test/unit -type f \( -name '*_test.cr' -o -name '*_spec.cr' \) | sort)

# Requires Elasticsearch listening on localhost:9250 (see README "Contribute").
# Explicit file globs are needed: `crystal spec <dir>` only picks up *_spec.cr
# files, and these specs are named *_test.cr.
run-test:
	@status=0; for dir in actions cat cluster indices ingest nodes snapshot tasks; do \
		echo "== $$dir"; crystal spec test/integration/$$dir/* || status=1; \
	done; exit $$status
