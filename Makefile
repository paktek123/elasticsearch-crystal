ELASTICSEARCH_URL ?= http://localhost:9250
export ELASTICSEARCH_URL

install:
	shards install
# ELASTICSEARCH_URL (default http://localhost:9250) is read from the environment by test/spec_helper.cr
run-test:
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/actions/*
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/cat/*
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/cluster/*
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/indices/*
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/ingest/*
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/nodes/*
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/snapshot/*
	ELASTICSEARCH_URL=$(ELASTICSEARCH_URL) crystal spec test/integration/tasks/*
