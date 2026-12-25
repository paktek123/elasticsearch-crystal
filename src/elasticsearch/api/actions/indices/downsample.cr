module Elasticsearch
  module API
    module Indices
      module Actions
        # Downsample a time series (TSDS) index into a new index (8.7+)
        #
        # The source index must be read-only (`index.blocks.write: true`), see `add_block`.
        #
        # @option arguments [String] :index The name of the time series index to downsample (*Required*)
        # @option arguments [String] :target_index The name of the index to create (*Required*)
        # @option arguments [Hash] :body The downsample configuration, e.g. `{"fixed_interval" => "1h"}` (*Required*)
        #
        # @see https://www.elastic.co/docs/reference/elasticsearch/rest-apis/downsample-data-stream
        #
        def downsample(arguments = {} of Symbol => String)
          {:index, :target_index, :body}.each do |name|
            if !arguments.has_key?(name) || arguments[name].nil?
              raise ArgumentError.new("Required argument '#{name}' missing")
            end
          end

          arguments = arguments.dup
          source = arguments.delete(:index)
          target = arguments.delete(:target_index)
          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify(Utils.__single_name(source, "index"), "_downsample", Utils.__single_name(target, "target_index"))
          params = Utils.__validate_and_extract_params arguments, [] of Symbol

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
