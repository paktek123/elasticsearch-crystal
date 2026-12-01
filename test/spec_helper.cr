require "../src/elasticsearch/api"
require "spec"
require "json"
require "yaml"
require "uri"
require "http/client"

module Elasticsearch
  module Test
    class Client < Elasticsearch::API::Client
      def initialize(@settings : Hash(Symbol, Int32 | String))
        super
      end
    end

    DEFAULT_URL = "http://localhost:9250"

    # Cluster URL for the test suite, read from ELASTICSEARCH_URL.
    def self.url : URI
      raw = ENV["ELASTICSEARCH_URL"]?
      raw = DEFAULT_URL if raw.nil? || raw.empty?
      URI.parse(raw)
    end

    # Client settings (host, port, scheme) parsed from ELASTICSEARCH_URL.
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

    # Raw request against the test cluster, independent of the client under test.
    def self.request(method : String, path : String) : HTTP::Client::Response
      uri = url
      http = HTTP::Client.new(uri)
      http.connect_timeout = 5.seconds
      http.read_timeout = 60.seconds
      begin
        http.exec(method, "/#{path}")
      ensure
        http.close
      end
    end

    # Block until the cluster reports at least yellow status.
    def self.wait_for_cluster(attempts = 30)
      attempts.times do
        begin
          response = request("GET", "_cluster/health?wait_for_status=yellow&timeout=30s")
          return if response.status_code == 200
        rescue ex : IO::Error | Socket::Error
          # cluster not accepting connections yet
        end
        sleep 1.second
      end
      raise "Elasticsearch at #{url} was not ready (yellow status) in time"
    end

    # Delete indices, templates and snapshot repositories created by specs.
    # System objects (names starting with "." or containing "@") are kept.
    def self.wipe_cluster
      names(request("GET", "_cat/indices?format=json&h=index&expand_wildcards=all"), "index").each do |name|
        request("DELETE", "#{URI.encode_path_segment(name)}") unless system_name?(name)
      end

      names(request("GET", "_index_template"), "index_templates", "name").each do |name|
        request("DELETE", "_index_template/#{URI.encode_path_segment(name)}") unless system_name?(name)
      end

      legacy = request("GET", "_template")
      if legacy.status_code == 200
        JSON.parse(legacy.body).as_h.each_key do |name|
          request("DELETE", "_template/#{URI.encode_path_segment(name)}") unless system_name?(name)
        end
      end

      repositories = request("GET", "_snapshot")
      if repositories.status_code == 200
        JSON.parse(repositories.body).as_h.each_key do |name|
          request("DELETE", "_snapshot/#{URI.encode_path_segment(name)}")
        end
      end
    end

    private def self.system_name?(name : String) : Bool
      name.starts_with?('.') || name.includes?('@')
    end

    private def self.names(response : HTTP::Client::Response, *path) : Array(String)
      return [] of String unless response.status_code == 200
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

Spec.before_suite { Elasticsearch::Test.wait_for_cluster }
Spec.after_each { Elasticsearch::Test.wipe_cluster }
