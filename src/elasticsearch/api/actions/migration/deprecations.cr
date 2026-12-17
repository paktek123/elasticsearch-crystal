module Elasticsearch
  module API
    module Migration
      module Actions
        # Retrieve information about different cluster, node, and index level settings that use deprecated features
        #
        # @option arguments [String] :index Comma-separated list of data streams or indices to check (optional)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/migration-api-deprecation.html
        #
        def deprecations(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          index = arguments[:index]?.try(&.as(String)) || ""
          # __escape is not a URL encoder, so refuse characters that would change the request target.
          if index =~ /[\/?#%\s]/ || index.split(',').any? { |name| name == "." || name == ".." }
            raise ArgumentError.new "Invalid :index, it must not contain / ? # % whitespace, or be . or .."
          end
          path = Utils.__pathify Utils.__listify(index), "_migration/deprecations"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
