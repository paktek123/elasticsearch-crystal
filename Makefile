.PHONY: install format build run-test

install:
	shards install

format:
	crystal tool format --check src test

build:
	crystal build --no-codegen src/elasticsearch/api.cr

# Requires Elasticsearch listening on localhost:9250 (see README "Contribute").
# Explicit file globs are needed: `crystal spec <dir>` only picks up *_spec.cr
# files, and these specs are named *_test.cr.
run-test:
	@status=0; for dir in actions cat cluster indices ingest nodes snapshot tasks; do \
		echo "== $$dir"; crystal spec test/integration/$$dir/* || status=1; \
	done; exit $$status
