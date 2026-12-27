# Runs the security YAML API tests against a security-enabled cluster; see
# `make yaml-tests-secured`. The client comes from Elasticsearch::Test.secured_client,
# see there for the environment variables.
#
# Requires spec_helper_base (not spec_helper): the plain helper waits for, and wipes, an
# unsecured cluster at ES_CRYSTAL_TEST_URL.
require "../spec_helper_base"
require "./examples"

# Folders and files under `tests/` that are run.
SECURED_ENABLED = ["security", "ssl.yml"]

# Files that cannot pass yet, by path under `tests/`, each with the reason and issue number.
SECURED_SKIP = {} of String => String

# Skipped on 8.x clusters only, in addition to `SECURED_SKIP`.
SECURED_SKIP_8 = {
  "security/10_api_key_basic.yml" => "the 8.19 test expects a String where Elasticsearch returns a list, #475",
}

describe "elasticsearch-clients-tests (secured)" do
  if client = Elasticsearch::Test.secured_client
    # The tests create and delete users, roles and keys.
    host = ENV["ES_SECURE_HOST"]?.presence || "localhost"
    unless Elasticsearch::Test::LOCAL_HOSTS.includes?(host) || ENV["ES_TEST_ALLOW_REMOTE"]? == "1"
      raise "Refusing to run against #{host}: it is not a local cluster. Set ES_TEST_ALLOW_REMOTE=1 to allow it."
    end

    skip = SECURED_SKIP
    if client.info.as(JSON::Any)["version"]["number"].as_s.starts_with?("8.")
      skip = skip.merge(SECURED_SKIP_8)
    end

    Elasticsearch::YamlRunner.define_examples(client, SECURED_ENABLED, skip)
  else
    pending "runs the security tests (#{Elasticsearch::Test.secured_skip_reason})" { }
  end
end
