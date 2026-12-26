require "json"

require "./query"

module Elasticsearch
  module DSL
    # One aggregation, possibly with sub-aggregations. Build one with `DSL::A`.
    class Aggregation
      include Renderable

      def initialize(@type : String, @params : Hash(String, JSON::Any),
                     @aggregations = {} of String => Aggregation)
      end

      # Returns a copy with a sub-aggregation added (or replaced) under `name`.
      def aggs(name, aggregation : Aggregation) : Aggregation
        Aggregation.new(@type, @params, @aggregations.merge({name.to_s => aggregation}))
      end

      def to_json(json : JSON::Builder) : Nil
        json.object do
          json.field(@type) { @params.to_json(json) }
          json.field("aggs") { @aggregations.to_json(json) } unless @aggregations.empty?
        end
      end
    end

    # Aggregation helpers. Extra named arguments are passed on as options.
    #
    # ```
    # A = Elasticsearch::DSL::A
    # A.terms("genre", size: 5).aggs("avg_price", A.avg("price"))
    # ```
    module A
      extend self

      def terms(field, **options) : Aggregation
        build("terms", field, options)
      end

      # Needs `calendar_interval:` or `fixed_interval:`.
      def date_histogram(field, **options) : Aggregation
        build("date_histogram", field, options)
      end

      def avg(field, **options) : Aggregation
        build("avg", field, options)
      end

      def sum(field, **options) : Aggregation
        build("sum", field, options)
      end

      def min(field, **options) : Aggregation
        build("min", field, options)
      end

      def max(field, **options) : Aggregation
        build("max", field, options)
      end

      private def build(type : String, field, options : NamedTuple) : Aggregation
        Aggregation.new(type, DSL.object(options).merge({"field" => DSL.json(field.to_s)}))
      end
    end
  end
end
