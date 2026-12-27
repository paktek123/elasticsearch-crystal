module Elasticsearch
  module API
    module Cluster
      module Actions
        # Returns cluster information for the given target(s).
        #
        # @example
        #
        #     client.cluster.info({:target => "http"})
        #
        # @option arguments [String] :target Limit the information returned to the specified target(s):
        #                                    a comma-separated list of `_all`, `http`, `ingest`, `thread_pool`, `script` (Required)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/cluster-info.html
        #
        def info(arguments = {} of Symbol => String)
          arguments = arguments.dup
          unless arguments[:target]?
            raise ArgumentError.new("Required argument 'target' missing")
          end

          valid_targets = ["_all", "http", "ingest", "thread_pool", "script"]
          targets = arguments.delete(:target).to_s.split(',').map(&.strip) # a String; Array values are not supported
          targets.each do |t|
            unless valid_targets.includes?(t)
              raise ArgumentError.new("Invalid target '#{t}', expected one of: #{valid_targets.join(", ")}")
            end
          end

          valid_params = [] of Symbol

          method = "GET"
          path = Utils.__pathify "_info", Utils.__listify(targets.join(","))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
