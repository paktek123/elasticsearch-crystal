module Elasticsearch
  module API
    module Ingest
      module Actions
        # Return download statistics of the GeoIP2 databases used by the geoip processor
        # (Elasticsearch 7.13+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/geoip-processor.html
        #
        def geo_ip_stats(arguments = {} of Symbol => String)
          method = "GET"
          path = "_ingest/geoip/stats"
          params = Utils.__validate_and_extract_params arguments
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
