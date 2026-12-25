require "../src/elasticsearch/api"
require "spec"
require "json"
require "yaml"
require "uri"
require "http/client"

module Elasticsearch
  module Test
    class Client < Elasticsearch::API::Client
    end

    DEFAULT_URL = "http://localhost:9250"

    # Cluster URL for the test suite, read from ES_CRYSTAL_TEST_URL. A project-specific
    # variable (not ELASTICSEARCH_URL) so that a URL exported for other tooling can never
    # point this suite, which deletes data after every spec, at the wrong cluster.
    def self.url : URI
      raw = ENV["ES_CRYSTAL_TEST_URL"]?
      raw = DEFAULT_URL if raw.nil? || raw.empty?
      URI.parse(raw)
    end

    # URL without credentials, safe to print in messages and logs.
    def self.safe_url : String
      uri = url.dup
      uri.user = nil
      uri.password = nil
      uri.to_s
    end

    # Client settings (host, port, scheme) parsed from ES_CRYSTAL_TEST_URL.
    # The client itself still always uses http and ignores :scheme.
    # TODO: pass user/password from the URL once basic auth support (#15) lands.
    def self.settings : Hash(Symbol, Int32 | String)
      uri = url
      scheme = uri.scheme || "http"
      {
        :host   => uri.host || "localhost",
        :port   => uri.port || (scheme == "https" ? 443 : 9200),
        :scheme => scheme,
      } of Symbol => Int32 | String
    end

    # Shared client for all specs.
    def self.client : Client
      Client.new(settings)
    end

    # Why the secured specs cannot run with this environment, or nil when they can.
    def self.secured_skip_reason : String?
      return "ELASTIC_PASSWORD not set" unless ENV["ELASTIC_PASSWORD"]?.presence
      return if ENV["ES_CA_FILE"]?.presence || LOCAL_HOSTS.includes?(secured_host)
      "set ES_CA_FILE for a non-local host"
    end

    private def self.secured_host : String
      ENV["ES_SECURE_HOST"]?.presence || "localhost"
    end

    # Client for a security-enabled cluster (https, basic auth as `elastic`), built from
    # ELASTIC_PASSWORD, ES_SECURE_HOST (default localhost), ES_SECURE_PORT (default 9200)
    # and ES_CA_FILE (path to http_ca.crt). Certificate verification is only disabled
    # for a local host without ES_CA_FILE. Returns nil when `secured_skip_reason` is set.
    # `password` overrides ELASTIC_PASSWORD, e.g. to test rejected credentials.
    # `bearer_token` authenticates with that token instead of basic auth.
    def self.secured_client(password : String? = nil, bearer_token : String? = nil) : Client?
      return if secured_skip_reason

      settings = Elasticsearch::API::Common::Settings{
        :scheme => "https",
        :host   => secured_host,
        :port   => (ENV["ES_SECURE_PORT"]?.presence || "9200").to_i,
      }
      if bearer_token
        settings[:bearer_token] = bearer_token
      else
        settings[:user] = "elastic"
        settings[:password] = password || ENV["ELASTIC_PASSWORD"]
      end
      if ca = ENV["ES_CA_FILE"]?.presence
        settings[:ca_file] = ca
      else
        settings[:verify] = false
      end
      Client.new(settings)
    end

    # Raw request against the test cluster, independent of the client under test.
    # Any path prefix in the URL (e.g. a proxy at http://host/es) is kept.
    def self.request(method : String, path : String) : HTTP::Client::Response
      uri = url
      http = HTTP::Client.new(uri)
      http.connect_timeout = 5.seconds
      http.read_timeout = 60.seconds
      begin
        http.exec(method, "#{uri.path.rstrip('/')}/#{path}")
      ensure
        http.close
      end
    end

    # Block until the cluster reports at least yellow status. Fails fast on 401/403.
    def self.wait_for_cluster(attempts = 30)
      last = "no response"
      attempts.times do
        begin
          response = request("GET", "_cluster/health?wait_for_status=yellow&timeout=30s")
          return if response.status_code == 200
          if response.status_code == 401 || response.status_code == 403
            raise "Elasticsearch at #{safe_url} rejected the request (HTTP #{response.status_code}); the test suite needs a cluster without authentication"
          end
          last = "HTTP #{response.status_code}"
        rescue ex : IO::Error | Socket::Error
          last = ex.message || ex.class.name
        end
        sleep 1.second
      end
      raise "Elasticsearch at #{safe_url} was not ready (yellow status) in time; last result: #{last}"
    end

    LOCAL_HOSTS = ["localhost", "127.0.0.1", "::1", "[::1]"]

    # wipe_cluster deletes data, so it only runs against a local cluster unless
    # ES_TEST_ALLOW_REMOTE=1 is set.
    def self.ensure_wipe_allowed
      return if ENV["ES_TEST_ALLOW_REMOTE"]? == "1"
      host = url.host || "localhost"
      return if LOCAL_HOSTS.includes?(host)
      raise "Refusing to wipe #{safe_url}: it is not a local cluster. Set ES_TEST_ALLOW_REMOTE=1 to allow it."
    end

    # Built-in stack templates (no "." prefix and no "@" in the name) that must survive a wipe.
    BUILTIN_TEMPLATES         = ["logs", "metrics", "synthetics", "traces", "ilm-history-7", "slm-history-7"]
    BUILTIN_TEMPLATE_PREFIXES = ["logs-", "metrics-", "traces-", "synthetics-", "profiling-", "elastic-connectors",
                                 "behavioral_analytics-", "search-acl-filter", "ilm-history-", "slm-history-",
                                 "entities_", "security_", "data-streams-"]

    # Delete indices, templates and snapshot repositories created by specs.
    # System objects (names starting with "." or containing "@") and built-in
    # stack templates are kept. Raises if the cluster answers unexpectedly.
    # TODO: data streams are not deleted (their backing indices are .ds-*).
    def self.wipe_cluster
      ensure_wipe_allowed

      names(checked("GET", "_cat/indices?format=json&h=index&expand_wildcards=all"), "index").each do |name|
        checked("DELETE", URI.encode_path_segment(name)) unless system_name?(name)
      end

      names(checked("GET", "_index_template"), "index_templates", "name").each do |name|
        checked("DELETE", "_index_template/#{URI.encode_path_segment(name)}") unless keep_template?(name)
      end

      legacy = checked("GET", "_template", [200, 404])
      if legacy.status_code == 200
        JSON.parse(legacy.body).as_h.each_key do |name|
          checked("DELETE", "_template/#{URI.encode_path_segment(name)}") unless keep_template?(name)
        end
      end

      repositories = checked("GET", "_snapshot", [200, 404])
      if repositories.status_code == 200
        JSON.parse(repositories.body).as_h.each_key do |name|
          checked("DELETE", "_snapshot/#{URI.encode_path_segment(name)}") unless system_name?(name) || name == "found-snapshots"
        end
      end

      # Deletions are queued cluster-state updates; wait for them to finish so the
      # next spec does not see pending tasks (same as the Java/Python REST harnesses).
      checked("GET", "_cluster/health?wait_for_events=languid&timeout=30s")
    end

    # Request that raises unless the status is one of `ok` (DELETE also accepts 404).
    private def self.checked(method : String, path : String, ok : Array(Int32) = [200]) : HTTP::Client::Response
      response = request(method, path)
      ok += [404] if method == "DELETE"
      unless ok.includes?(response.status_code)
        raise "#{method} /#{path} on #{safe_url} returned HTTP #{response.status_code}: #{response.body}"
      end
      response
    end

    private def self.system_name?(name : String) : Bool
      name.starts_with?('.') || name.includes?('@')
    end

    private def self.keep_template?(name : String) : Bool
      system_name?(name) || BUILTIN_TEMPLATES.includes?(name) || BUILTIN_TEMPLATE_PREFIXES.any? { |prefix| name.starts_with?(prefix) }
    end

    private def self.names(response : HTTP::Client::Response, *path) : Array(String)
      data = JSON.parse(response.body)
      data = data[path[0]] if path.size > 1
      data.as_a.map { |item| item[path.last].as_s }
    end

    # Version of the cluster under test, e.g. SemanticVersion 9.5.7.
    def self.es_version : SemanticVersion
      @@es_version ||= begin
        number = JSON.parse(request("GET", "").body)["version"]["number"].as_s
        SemanticVersion.parse(number.split('-').first)
      end
    end

    # True if the cluster version satisfies a requirement like ">= 9.0" or "< 9".
    # A bare version without an operator means exactly that version: "9" is == 9.0.0,
    # not "any 9.x". Use an explicit operator (">= 9", "< 10") for ranges.
    def self.es_version?(requirement : String) : Bool
      match = requirement.strip.match(/\A(>=|<=|>|<|==|=)?\s*(\d+(?:\.\d+){0,2})\z/)
      raise ArgumentError.new("Invalid version requirement: #{requirement.inspect}") unless match
      parts = match[2].split('.')
      (3 - parts.size).times { parts << "0" }
      wanted = SemanticVersion.parse(parts.join('.'))
      current = es_version
      case match[1]?
      when ">=" then current >= wanted
      when "<=" then current <= wanted
      when ">"  then current > wanted
      when "<"  then current < wanted
      else           current == wanted
      end
    end
  end
end

# Mark the running spec as pending unless the cluster version matches,
# e.g. `skip_unless_es(">= 9.0")` at the top of an `it` block.
def skip_unless_es(requirement : String)
  pending!("requires Elasticsearch #{requirement}") unless Elasticsearch::Test.es_version?(requirement)
end
