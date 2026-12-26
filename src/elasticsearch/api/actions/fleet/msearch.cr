module Elasticsearch
  module API
    module Fleet
      module Actions
        # Run several Fleet searches in one request (Elasticsearch 7.16+, experimental).
        #
        # The body is serialised as NDJSON, as for `msearch`. Give `wait_for_checkpoints`,
        # `wait_for_checkpoints_timeout` and `allow_partial_search_results` in the header of
        # each search: Elasticsearch rejects them as URL parameters of this API.
        #
        # @example
        #
        #     client.fleet.msearch({:index => "my-index", :body => [
        #       {"wait_for_checkpoints" => [10]}, {"query" => {"match_all" => {} of String => String}},
        #     ]})
        #
        # @option arguments [String] :index A single default index, or an alias of a single index
        # @option arguments [Array|String] :body The request definitions (header and body pairs) (*Required*)
        #
        # The URL parameters of the multi search API are accepted.
        #
        def msearch(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end

          arguments = arguments.dup
          index = arguments.delete(:index)
          index = Utils.__single_name(index, "index") unless index.nil? || index == ""
          # Narrow the type: the Hash values are a union with those of the other arguments
          body = case payload = arguments.delete(:body)
                 when String, Array then Utils.__ndjson(payload)
                 else                    raise ArgumentError.new("Argument 'body' must be an Array or a String")
                 end

          valid_params = [
            :allow_no_indices,
            :ccs_minimize_roundtrips,
            :expand_wildcards,
            :ignore_throttled,
            :ignore_unavailable,
            :max_concurrent_searches,
            :max_concurrent_shard_requests,
            :pre_filter_shard_size,
            :rest_total_hits_as_int,
            :search_type,
            :typed_keys,
          ]
          params = {} of Symbol => String
          Utils.__validate_and_extract_params(arguments, valid_params).each do |k, v|
            params[k] = v.is_a?(Array) ? v.join(",") : v.to_s
          end

          path = Utils.__pathify(index.to_s, "_fleet", "_fleet_msearch")
          perform_request("POST", path, params, body, headers: {"Content-Type" => "application/x-ndjson"}).body
        end
      end
    end
  end
end
