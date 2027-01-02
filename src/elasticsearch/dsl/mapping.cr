require "json"

require "./query"

module Elasticsearch
  module DSL
    # An index mapping. Every method returns a new `Mapping` and leaves the receiver
    # as it was. Pass one as the `:body` of `client.indices.put_mapping`, or as
    # `"mappings"` in the body of `client.indices.create`.
    #
    # ```
    # comment = Elasticsearch::DSL::Mapping.new.field("author", "keyword")
    # mapping = Elasticsearch::DSL::Mapping.new
    #   .field("title", "text", analyzer: "english")
    #   .nested("comments", comment)
    #   .meta(dynamic: "strict")
    # client.indices.create({:index => "books", :body => {"mappings" => mapping}})
    # ```
    #
    # Type names and options are not validated here: they are sent as given and the
    # server rejects what it does not know. Options that are nil are left out.
    class Mapping
      include Renderable

      # Top-level keys with their own methods, so `meta` cannot set them.
      private RESERVED = %w(properties runtime)

      # Never changed in place: copies share them.
      @properties = {} of String => JSON::Any
      @runtime_fields = {} of String => JSON::Any
      @top_level = {} of String => JSON::Any

      protected getter properties, runtime_fields, top_level
      protected setter properties, runtime_fields, top_level

      # Adds (or replaces) the field called `name`. Multi-fields go in `fields:`.
      #
      # `field("title", "text", fields: {raw: {type: "keyword"}})`
      def field(name, type : String | Symbol, **options) : Mapping
        definition = DSL.object(options)
        definition["type"] = DSL.json(type.to_s)
        with_property(name, definition)
      end

      # Adds (or replaces) an object field with the fields of `mapping`. Options such
      # as `dynamic:` are named arguments. Raises `ArgumentError` if `mapping` has
      # runtime fields or `meta` keys, which belong to the top level only.
      def object(name, mapping : Mapping, **options) : Mapping
        with_subfields(name, "object", mapping, DSL.object(options))
      end

      # Like `object`, for a `nested` field: each element of an array is queried on its own.
      def nested(name, mapping : Mapping, **options) : Mapping
        with_subfields(name, "nested", mapping, DSL.object(options))
      end

      # Adds (or replaces) a runtime field, computed when searching.
      #
      # `runtime("day", "keyword", script: "emit(doc['at'].value.dayOfWeekEnum.toString())")`
      def runtime(name, type : String | Symbol, **options) : Mapping
        definition = DSL.object(options)
        definition["type"] = DSL.json(type.to_s)
        copy = dup
        copy.runtime_fields = @runtime_fields.merge({name.to_s => JSON::Any.new(definition)})
        copy
      end

      # Sets the other top-level keys, such as `dynamic`, `_source`, `_routing`,
      # `_meta` or `dynamic_templates`, replacing earlier values. Raises
      # `ArgumentError` for `properties` and `runtime`: use `field` and `runtime`.
      def meta(**options) : Mapping
        added = DSL.object(options)
        if name = RESERVED.find { |key| added.has_key?(key) }
          raise ArgumentError.new("'#{name}' has its own method and cannot be set with meta")
        end
        copy = dup
        copy.top_level = @top_level.merge(added)
        copy
      end

      def to_json(json : JSON::Builder) : Nil
        json.object do
          @top_level.each { |key, value| json.field(key) { value.to_json(json) } }
          json.field("properties") { @properties.to_json(json) } unless @properties.empty?
          json.field("runtime") { @runtime_fields.to_json(json) } unless @runtime_fields.empty?
        end
      end

      private def with_subfields(name, type : String, mapping : Mapping, definition) : Mapping
        unless mapping.runtime_fields.empty? && mapping.top_level.empty?
          raise ArgumentError.new("the mapping of '#{name}' can only have fields; pass options such as dynamic: instead")
        end
        definition["type"] = DSL.json(type)
        definition["properties"] = DSL.json(mapping.properties)
        with_property(name, definition)
      end

      private def with_property(name, definition : Hash(String, JSON::Any)) : Mapping
        copy = dup
        copy.properties = @properties.merge({name.to_s => JSON::Any.new(definition)})
        copy
      end
    end
  end
end
