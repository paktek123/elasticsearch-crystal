module Elasticsearch
  module API
    module Actions
      # Search a vector tile of a `geo_point` or `geo_shape` field. The response is a
      # binary Mapbox vector tile: it is not parsed, and is returned as a String holding
      # the raw bytes (use `to_slice` to get `Bytes`).
      #
      # @example
      #
      #     tile = client.search_mvt({:index => "museums", :field => "location",
      #                               :zoom => 13, :x => 4207, :y => 2692}).as(String)
      #     File.write("tile.mvt", tile.to_slice)
      #
      # @option arguments [String|Array] :index A comma-separated list (or array) of index names (*Required*)
      # @option arguments [String] :field The geospatial field to return (*Required*)
      # @option arguments [Number] :zoom Zoom level of the tile (*Required*)
      # @option arguments [Number] :x X coordinate of the tile (*Required*)
      # @option arguments [Number] :y Y coordinate of the tile (*Required*)
      # @option arguments [Hash] :body The search definition: `query`, `aggs`, `fields`, `size`, etc.
      # @option arguments [Boolean] :exact_bounds Whether the meta layer holds the bounds of the features
      # @option arguments [Number] :extent The size, in pixels, of a side of the tile
      # @option arguments [String] :grid_agg The aggregation used for the grid (geotile, geohex)
      # @option arguments [Number] :grid_precision Additional zoom levels of the grid
      # @option arguments [String] :grid_type The geometry type of the grid features (grid, point, centroid)
      # @option arguments [Number] :size Maximum number of features in the hits layer
      # @option arguments [Boolean|Number] :track_total_hits Indicate if the number of documents that match the query should be tracked; a number or boolean
      # @option arguments [Boolean] :with_labels Whether to add label position features
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-search-mvt
      #
      def search_mvt(arguments = {} of Symbol => String)
        # `dup`: the path parts are removed, and the caller's Hash must stay intact
        arguments = arguments.dup
        index = Utils.__name_list(arguments.delete(:index), "index")
        field, zoom, x, y = {:field, :zoom, :x, :y}.map do |name|
          Utils.__path_segment(arguments.delete(name), name.to_s)
        end

        valid_params = [:exact_bounds, :extent, :grid_agg, :grid_precision, :grid_type, :size, :track_total_hits, :with_labels]

        path = Utils.__pathify(index, "_mvt", field, zoom, x, y)
        params = Utils.__validate_and_extract_params arguments, valid_params
        # An explicit Content-Type: with `:compatibility_version` set, a versioned one
        # would not match the unversioned Accept and Elasticsearch rejects the request.
        headers = {"Accept" => "application/vnd.mapbox-vector-tile", "Content-Type" => "application/json"}

        perform_request("POST", path, params, arguments[:body]?, headers: headers).body
      end
    end
  end
end
