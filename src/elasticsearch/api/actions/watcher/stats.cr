module Elasticsearch
  module API
    module Watcher
      module Actions
        # Get watcher statistics
        #
        # @option arguments [String,Array] :metric Metrics to include: _all, current_watches, queued_watches
        # @option arguments [Boolean] :emit_stacktraces Include stack traces of the running watches
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-watcher-stats
        #
        def stats(arguments = {} of Symbol => String)
          valid_params = [:emit_stacktraces]

          arguments = arguments.dup
          # Only an absent :metric means the default statistics; a blank one is an error.
          metric = arguments.has_key?(:metric) ? Utils.__name_list(arguments.delete(:metric), "metric") : ""

          method = "GET"
          path = Utils.__pathify("_watcher", "stats", metric)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
