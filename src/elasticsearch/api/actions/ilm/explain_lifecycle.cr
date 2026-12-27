module Elasticsearch
  module API
    module ILM
      module Actions
        # Show the current lifecycle status of one or more indices
        #
        # @option arguments [String,Array] :index The index name(s), or a pattern (*Required*)
        # @option arguments [Boolean] :only_errors Only show indices in an error step
        # @option arguments [Boolean] :only_managed Only show indices managed by ILM
        # @option arguments [String] :expand_wildcards Which indices a pattern matches: open, closed, hidden, none or all
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-explain-lifecycle.html
        #
        def explain_lifecycle(arguments = {} of Symbol => String)
          arguments = arguments.dup
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end
          valid_params = [:only_errors, :only_managed, :expand_wildcards, :master_timeout]

          index = arguments.delete(:index)

          method = "GET"
          path = Utils.__pathify(Utils.__encode_segment_list(index), "_ilm", "explain")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
