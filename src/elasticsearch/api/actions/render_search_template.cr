module Elasticsearch
  module API
    module Actions
      # Render a search template (inline source or stored by id) without executing it.
      #
      # @example Render a stored template
      #
      #     client.render_search_template({:id => "my_template", :body => {"params" => {"q" => "foo"}}})
      #
      # @option arguments [String] :id The id of the stored search template
      # @option arguments [Hash] :body The search definition template and its params
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/render-search-template-api.html
      #
      def render_search_template(arguments = {} of Symbol => String)
        arguments = arguments.clone
        id = arguments.delete(:id) || ""

        method = "POST"
        path = Utils.__pathify "_render", "template", Utils.__path_segment(id.to_s)

        params = Utils.__validate_and_extract_params arguments, [] of Symbol
        body = arguments.has_key?(:body) ? arguments[:body] : nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
